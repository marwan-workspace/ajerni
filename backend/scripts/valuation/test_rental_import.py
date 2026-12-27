"""Use generated observations only. No external services or personal records."""
import csv
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from rental_import import collect, main, normalize, save
from train import read_rows, train

SAMPLE = dict(property_group_id='group-1', permission_record_id='fixture-only',
              observed_on='2025-01-02', city='عمّان', property_type='شقق للإيجار',
              neighborhood='خلدا', area_sqm='١٢٥ م²', bedrooms='٢',
              furnished='مفروشة', rent_amount_jod='٤٬٢٠٠', rent_period='سنوي',
              lease_duration_months='١٢', price_type='asking')


class ImportTests(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)

    def write(self, name, data):
        f = self.base / name
        with f.open('w', encoding='utf-8-sig', newline='') as out:
            w = csv.DictWriter(out, fieldnames=data[0].keys())
            w.writeheader()
            w.writerows(data)
        return f

    def test_arabic_annual_price_and_redaction(self):
        sample = dict(SAMPLE, seller='private name', url='https://example.invalid/fixture',
                      phone='private contact', address='private address', title='free text')
        rows, counts = collect([self.write('arabic.csv', [sample])])
        self.assertEqual(counts['eligible'], 1)
        out = self.base / 'out.csv'
        save(out, rows)
        exported = out.read_text(encoding='utf-8-sig')
        for field in ('https:', 'private', 'free text', 'fixture-only', 'group-1'):
            self.assertNotIn(field, exported)
        data, _ = read_rows(out, 'rent')
        self.assertEqual(data[0][:5], ('خلدا', 125, 2, 'furnished', 350))
        with self.assertRaises(FileExistsError):
            save(out, [])
        self.assertEqual(out.read_text(encoding='utf-8-sig'), exported)

    def test_raw_and_converted_files_cannot_multiply_training_groups(self):
        source = self.write('raw.csv', [SAMPLE])
        rows, _ = collect([source])
        legacy = self.write('old.csv', rows)
        with self.assertRaisesRegex(ValueError, 'legacy'):
            collect([legacy, source])
        converted = self.base / 'converted.csv'
        save(converted, rows)
        for files in ([source, converted], [converted, source], [converted]):
            with self.subTest(files=files):
                self.assertEqual(collect(files)[0], rows)
        later = self.write('changed.csv', [dict(SAMPLE, rent_amount_jod='4800')])
        self.assertEqual(collect([converted, later])[0], [])

    def test_aliases_generic_price_requires_jod(self):
        d = dict(SAMPLE)
        for before, after in [('rent_amount_jod', 'price'), ('area_sqm', 'surface_area'),
                              ('observed_on', 'scraped_at')]:
            d[after] = d.pop(before)
        with self.assertRaisesRegex(ValueError, 'currency'):
            collect([self.write('ambiguous.csv', [d])])
        d.update(price='365.125', currency='JOD', rent_period='Monthly', property_type='Apartments for Rent')
        rows, counts = collect([self.write('mixed.csv', [d, dict(d, currency='USD')])])
        self.assertEqual(counts['currency'], 1)
        self.assertEqual(rows[0]['rent_amount_jod'], '365.125')
        self.assertEqual(rows[0]['rent_period'], 'month')

    def test_same_day_equivalent_year_and_month_quotes_preserve_one_group(self):
        a = dict(SAMPLE, neighborhood='Khalda', rent_amount_jod='4200.012')
        b = dict(a, neighborhood='KHALDA', rent_period='month', rent_amount_jod='350.001')
        for order in ([a, b], [b, a]):
            rows, counts = collect([self.write('pair.csv', order)])
            self.assertEqual(counts['conflicting_groups'], 0)
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0]['rent_period'], 'month')
            self.assertEqual(rows[0]['rent_amount_jod'], '350.001')
        for changes in (dict(rent_amount_jod='350.002'), dict(lease_duration_months='24'),
                        dict(permission_record_id='other'), dict(neighborhood='Different')):
            self.assertEqual(collect([self.write('pair.csv', [a, dict(b, **changes)])])[0], [])

    def test_decline_uncertain_or_ineligible_values(self):
        for changes in [dict(property_type='Apartments for Sale'), dict(city='Irbid'),
                        dict(rent_period='daily'), dict(lease_duration_months='1'), dict(furnished=''),
                        dict(property_group_id=''), dict(permission_record_id=''),
                        dict(rent_amount_jod='9e2'), dict(rent_amount_jod='-50'),
                        dict(rent_amount_jod='95,00'),dict(rent_amount_jod='0'),
                        dict(area_sqm='105-130'), dict(bedrooms='studio'),dict(observed_on='2999-01-01'),
                        dict(neighborhood='=SUM'),dict(neighborhood='Main Street 4'),
                        dict(price_type='closed')]:
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                normalize(dict(SAMPLE, **changes))

    def test_group_by_property_before_limit(self):
        a = self.write('new.csv', [SAMPLE, dict(SAMPLE, property_group_id='group-2')])
        b = self.write('old.csv', [dict(SAMPLE, observed_on='2024-12-30')])
        for files in [[a, b], [b, a]]:
            rows, counts = collect(files, limit=1)
            self.assertEqual(counts['duplicates'], 1)
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0]['observed_on'], '2024-12-30')

    def test_conflicting_first_day_is_excluded_in_any_order(self):
        original = self.write('a.csv', [SAMPLE])
        conflict = self.write('b.csv', [
            dict(SAMPLE, rent_amount_jod='٥٤٠٠'),
            dict(SAMPLE, observed_on='2025-02-01'),
            dict(SAMPLE, property_group_id='group-2'),
        ])
        for files in [[original, conflict], [conflict, original]]:
            rows, counts = collect(files)
            self.assertEqual([r['property_group_id'] for r in rows], [
                normalize(dict(SAMPLE, property_group_id='group-2'))['property_group_id']
            ])
            self.assertEqual(counts['conflicting_groups'], 1)
        combined = self.write('trainer.csv', [SAMPLE, dict(SAMPLE, bedrooms='4')])
        self.assertEqual(read_rows(combined, 'rent')[0], [])

    def test_equivalent_prices_and_later_conflicts_do_not_drop_first_day(self):
        first = dict(SAMPLE, observed_on='2024-12-31')
        f = self.write('equal.csv', [SAMPLE, dict(SAMPLE, bedrooms='4'), first,
                                    dict(first, rent_amount_jod='4200.000')])
        rows, counts = collect([f])
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]['observed_on'], '2024-12-31')
        self.assertEqual(counts['conflicting_groups'], 0)
        self.assertEqual(collect([self.write('reverse.csv', [dict(first, rent_amount_jod='4200.000'), first])])[0], rows)

    def test_one_day_and_sales_are_not_training_evidence(self):
        sales = self.write('sales.csv', [dict(property_type='Apartments for Sale', price='140,000')])
        with self.assertRaisesRegex(ValueError, 'Missing rental columns'):
            collect([sales])
        one_day = self.write('one.csv', [dict(SAMPLE, property_group_id=str(i)) for i in range(200)])
        out = self.base / 'train.csv'
        save(out, collect([one_day])[0])
        with self.assertRaisesRegex(ValueError,'dates'):
            train(out, 'rent')

    def test_multiday_fixture_through_cli_and_model(self):
        data = []
        for i in range(360):
            sqm = 80 + i % 26
            data.append(dict(SAMPLE, property_group_id='unit-' + str(i), area_sqm=sqm,
                             observed_on=f'2025-{1+i//30:02d}-03', rent_period='month',
                             furnished='yes' if i % 2 else 'no', rent_amount_jod=sqm*(6 if i % 2 else 4)))
        source = self.write('local.csv', data)
        out = self.base / 'ready.csv'
        with patch('builtins.print'):
            main(['--input', str(source), '--out', str(out)])
        model = train(out, 'rent')
        self.assertEqual(model['training'], 210)
        self.assertEqual(model['calibration'], 60)
        self.assertEqual(model['metrics']['testRows'], 90)
        self.assertLess(model['metrics']['maeJod'], model['metrics']['baselineMaeJod'])

    def test_direct_training_uses_same_privacy_and_first_observation_rules(self):
        base = normalize(SAMPLE)
        path = self.write("direct.csv", [
            dict(base, observed_on='2025-04-02', rent_amount_jod='6000'),
            base,
            dict(base, property_group_id='unit-2', neighborhood='Example Street'),
            dict(base, property_group_id='unit-3', observed_on='2999-01-01'),
        ])
        rows, counts = read_rows(path, 'rent')
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0][4:6], (350, '2025-01-02'))
        self.assertEqual(counts['duplicate'], 1)

    def test_minimum_three_date_split_keeps_whole_dates_separate(self):
        base = normalize(SAMPLE)
        data = []
        for i in range(150):
            day = 1 if i < 100 else 2 if i < 125 else 3
            data.append(dict(base, property_group_id=str(i), observed_on=f'2025-04-0{day}',
                             rent_amount_jod=4200 + 120 * (i % 3)))
        path = self.write("three.csv", list(reversed(data)))
        model = train(path, 'rent')
        self.assertEqual((model['training'], model['calibration'], model['metrics']['testRows']),
                         (100, 25, 25))
        two_days = [dict(r, observed_on='2025-04-02') if i >= 125 else r
                    for i, r in enumerate(data)]
        path = self.write("two.csv", two_days)
        with self.assertRaisesRegex(ValueError, 'dates'):
            train(path, 'rent')
