"""Run with python -B -m unittest discover -s backend/scripts/valuation."""
import csv
import json
import tempfile
import unittest
from pathlib import Path

from train import benchmarks, read_rows, select_sale_fit, train


class TrainingTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.path = Path(folder.name) / "observations.csv"

    def write(self, data):
        with self.path.open("w", newline="", encoding="utf-8") as f:
            out = csv.DictWriter(f, fieldnames=data[0].keys())
            out.writeheader()
            out.writerows(data)

    def test_arabic_export_still_filters_address_text(self):
        row = dict(property_type='Apartments for Sale', price='95000',
                   neighborhood='خلدا', surface_area='180 m2', bedrooms='3',
                   city='عمان', currency='دينار أردني',
                   building_age='1 - 5 years', scraped_at='2026-10-01T12:00')
        self.write([row, dict(row, neighborhood='شارع 12'),
                    dict(row, neighborhood='عمارة 9')])
        rows, counts = read_rows(self.path, 'sale')
        self.assertEqual([r[0] for r in rows], ['خلدا'])
        self.assertEqual(counts['missing_or_outside_scope'], 2)

    def test_sale_selection_uses_training_groups_only(self):
        training = [('Sample', 100 + i % 65, 2, 'new', 70000 + i * 30,
                     '2026-10-01', i % 65) for i in range(130)]
        params, audit = select_sale_fit(training)
        self.assertEqual(audit['foldSupport'], [24, 26, 26, 26, 24])
        self.assertLessEqual(audit['selectedMaeJod'], audit['defaultMaeJod'])
        self.assertEqual(audit['params'], params)
        self.assertEqual(audit['candidates'], 12)
        for slot in (80, 99):
            with self.assertRaisesRegex(ValueError, 'training slots'):
                select_sale_fit(training + [training[0][:6] + (slot,)])
        sparse_params, sparse = select_sale_fit(training[:17])
        self.assertIsNone(sparse['selectedMaeJod'])
        self.assertEqual(sparse_params, dict(shrinkage=1.5, cutoff=0.18, area_weight=False))

    def test_unseen_test_prices_do_not_touch_the_model_or_its_ranges(self):
        rows = [dict(property_type='Apartments for Sale', price=str(500 * size),
                     neighborhood='Sample', surface_area=f'{size} m2', bedrooms='3',
                     building_age='1 - 5 years', scraped_at='2026-10-01T12:00')
                for size in range(90, 410)]
        self.write(rows)
        source, _ = read_rows(self.path, 'sale')
        first = train(self.path, 'sale')
        for record, data in zip(rows, source):
            if data[6] >= 80:
                record['price'] = str(data[4] * 2)
        self.write(rows)
        second = train(self.path, 'sale')
        self.assertEqual(first['weights'], second['weights'])
        self.assertEqual(first['metrics']['trainingValidation'], second['metrics']['trainingValidation'])
        self.assertEqual(second['radius'], first['radius'])
        self.assertEqual(second['typicalRadius'], first['typicalRadius'])
        self.assertGreater(second['metrics']['maeJod'], first['metrics']['maeJod'])

    def test_sale_is_not_rent(self):
        row = dict(property_type='Apartments for Sale', price='95,000',
                   neighborhood='Test', surface_area='180 m2', bedrooms='3',
                   building_age='1 - 5 years', scraped_at='2026-10-01T12:00')
        self.write([row, row, dict(row, property_type='Villas for Sale')])
        rows, counts = read_rows(self.path, 'sale')
        self.assertEqual(len(rows), 1)
        self.assertEqual(counts['duplicate'], 1)
        with self.assertRaises(ValueError):
            train(self.path, 'rent')
        with self.assertRaises(ValueError):
            train(self.path, 'sale')

    def test_sale_observation_date_must_be_real_and_not_future(self):
        row = dict(property_type='Apartments for Sale', price='95000',
                   neighborhood='Sample', surface_area='180 m2', bedrooms='3',
                   building_age='1 - 5 years')
        self.write([dict(row, scraped_at=d) for d in
                    ['2999-01-01', '2025-04-01invalid', '2025-02-30']])
        rows, counts = read_rows(self.path, 'sale')
        self.assertEqual(rows, [])
        self.assertEqual(counts['missing_or_outside_scope'], 3)

    def test_sale_scope_identity_and_address_exclusion(self):
        row = dict(property_type='Apartments for Sale', price='95,000',
                   neighborhood='Sample', surface_area='180 m2', bedrooms='3',
                   building_age='1 - 5 years', scraped_at='2026-10-01T12:00',
                   currency='JOD', city='Amman')
        self.write([row, dict(row, neighborhood=' sample '),
                    dict(row, neighborhood='SAMPLE', price='96000'),
                    dict(row, currency='USD'), dict(row, city='Irbid'),
                    dict(row, neighborhood='Example Street 12'),
                    dict(row, neighborhood='Sample Unit A')])
        rows, counts = read_rows(self.path, 'sale')
        self.assertEqual(len(rows), 2)
        self.assertEqual(counts['duplicate'], 1)
        self.assertEqual(counts['missing_or_outside_scope'], 4)
        self.assertEqual(rows[0][6], rows[1][6])
        self.assertEqual(rows[0][0], rows[1][0])

    def test_monthly_normalization_and_future_holdout(self):
        data = []
        for i in range(360):
            size = 90 + i % 18
            annual = i % 3 == 0
            month = 1 + i // 30
            rent = (4 if i % 2 else 6) * size
            data.append(dict(property_group_id=str(i), observed_on=f'2025-{month:02d}-01',
                             permission_record_id='test', city='Amman', neighborhood='Sample',
                             property_type='apartment', area_sqm=size, bedrooms=2,
                             furnished='no' if i % 2 else 'yes', rent_amount_jod=rent * (12 if annual else 1),
                             rent_period='year' if annual else 'month', price_type='asking',
                             lease_duration_months=12))
        self.write(data + [data[0], dict(data[1], permission_record_id='')])
        rows, counts = read_rows(self.path, 'rent')
        # Export ordering is by date and hashed group. Check every monthly
        # equivalent against the original fixture independent of row order.
        expected = [(90 + i % 18, (4 if i % 2 else 6) * (90 + i % 18),
                     f'2025-{1 + i // 30:02d}-01') for i in range(360)]
        self.assertCountEqual([(r[1], r[4], r[5]) for r in rows], expected)
        self.assertEqual(counts['duplicate'], 1)
        model = train(self.path, 'rent')
        self.assertLess(model['metrics']['maeJod'], model['metrics']['baselineMaeJod'])
        self.assertEqual(model['metrics']['testRows'], 90)
        self.assertEqual(model['training'], 210)

        self.assertEqual(model['metrics']['abstained'], 0)
        self.assertGreaterEqual(model['metrics']['rmseJod'], model['metrics']['maeJod'])
        self.assertGreaterEqual(model['metrics']['medianAbsoluteErrorJod'], 0)
        self.assertEqual(model['metrics']['byNeighborhood']['Sample']['supported'], 90)
        self.assertEqual(model['observationDates'], 12)
        self.assertNotIn('laterHoldout', model)
        self.path = self.path.with_name("later.csv")
        later = [dict(r, observed_on='2026-01-01', neighborhood='SAMPLE',
                      property_group_id=f'new-{i}') for i, r in enumerate(data[:30])]
        self.write(later)
        original = self.path.with_name("observations.csv")
        evaluated = train(original, 'rent', later_path=self.path)
        self.assertEqual(evaluated['laterHoldout']['supported'], 30)
        self.assertEqual(evaluated['weights'], model['weights'])
        self.assertEqual(evaluated['radius'], model['radius'])
        self.assertNotIn("new-1", str(evaluated))
        for change in [dict(observed_on='2025-12-01'),dict(property_group_id='1')]:
            self.write([dict(later[0], **change), *later[1:]])
            with self.assertRaisesRegex(ValueError, 'later|overlap'):
                train(original, 'rent', later_path=self.path)

    def test_rent_index_rejects_ambiguous_cells_and_invalid_evidence(self):
        source = dict(name='Dawarna Rent Index', licence='CC BY 4.0 (attribution required)',
                      snapshot_date='2025-01-01')
        area = dict(name='Sample', rent_2bed=350, n_rent_2bed=8)

        def check(areas, meta=source):
            self.path.write_text(json.dumps(dict(meta=meta, areas=areas)), encoding='utf8')
            return benchmarks(self.path)['entries']

        self.assertEqual(check([area])[0]['median'], 350)
        self.assertEqual(check([dict(area, n_rent_2bed=7)]), [])
        for invalid in ([area, dict(area, name=' SAMPLE ')], [dict(area, rent_2bed=True)],
                        [dict(area, n_rent_2bed=8.5)], [dict(area, name=' ')],
                        [dict(area, rent_2bed=float('nan'))]):
            with self.assertRaises(ValueError):
                check(invalid)
        with self.assertRaises(ValueError):
            check([area], dict(source, snapshot_date='2999-01-01'))

    def test_unsupported_neighborhood_and_support_thresholds(self):
        def row(gid, day, neighborhood, i):
            size = 90 + (i % 15)
            furnished = 'yes' if i % 2 == 0 else 'no'
            rent = (6 if furnished == 'yes' else 4) * size
            return dict(property_group_id=gid, observed_on=day,
                        permission_record_id='test', city='Amman',
                        neighborhood=neighborhood, property_type='apartment',
                        area_sqm=size, bedrooms=2, furnished=furnished,
                        rent_amount_jod=rent, rent_period='month',
                        price_type='asking', lease_duration_months=12)

        training = (
            [row(f'tr-n-{i}', '2025-01-01', 'SupportedNorth', i) for i in range(85)]
            + [row(f'tr-e-{i}', '2025-01-01', 'EdgeEight', i) for i in range(8)]
            + [row(f'tr-t-{i}', '2025-01-01', 'TinySeven', i) for i in range(7)]
        )
        calibration = (
            [row(f'cal-n-{i}', '2025-02-01', 'SupportedNorth', i) for i in range(20)]
            + [row(f'cal-t-{i}', '2025-02-01', 'TinySeven', i) for i in range(5)]
        )
        test = (
            [row(f'tst-n-{i}', '2025-03-01', 'SupportedNorth', i) for i in range(13)]
            + [row(f'tst-e-{i}', '2025-03-01', 'EdgeEight', i) for i in range(7)]
            + [row(f'tst-t-{i}', '2025-03-01', 'TinySeven', i) for i in range(5)]
        )
        self.write(training + calibration + test)
        model = train(self.path, 'rent')
        self.assertEqual(set(model['segments'].keys()), {'SupportedNorth', 'EdgeEight'})
        self.assertNotIn('TinySeven', model['segments'])
        self.assertEqual(model['metrics']['calibrationUsed'], 20)
        self.assertEqual(model['metrics']['testRows'], 25)
        self.assertEqual(model['metrics']['supported'], 20)
        self.assertEqual(model['metrics']['abstained'], 5)
        self.assertEqual(model['metrics']['abstentionReasons'], {'district': 5})
        self.assertGreaterEqual(model['metrics']['ridgeMaeJod'], 0)
        self.assertGreaterEqual(model['metrics']['meanAbsolutePercent'], 0)
        self.assertEqual(set(model['metrics']['byNeighborhood'].keys()), {'SupportedNorth'})

        # Calibration with 19 supported + 6 unsupported rows must be rejected.
        self.write(
            training
            + [row(f'cal-n-{i}', '2025-02-01', 'SupportedNorth', i) for i in range(19)]
            + [row(f'cal-t-{i}', '2025-02-01', 'TinySeven', i) for i in range(6)]
            + test
        )
        with self.assertRaisesRegex(ValueError, 'Insufficient supported holdout examples'):
            train(self.path, 'rent')

        # Test with 19 supported + 6 unsupported rows must be rejected.
        self.write(
            training
            + calibration
            + [row(f'tst-n-{i}', '2025-03-01', 'SupportedNorth', i) for i in range(12)]
            + [row(f'tst-e-{i}', '2025-03-01', 'EdgeEight', i) for i in range(7)]
            + [row(f'tst-t-{i}', '2025-03-01', 'TinySeven', i) for i in range(6)]
        )
        with self.assertRaisesRegex(ValueError, 'Insufficient supported holdout examples'):
            train(self.path, 'rent')

        # Restore eligible base dataset and verify later holdout support boundary.
        self.write(training + calibration + test)
        later_path = self.path.with_name('later_unsupported.csv')
        with later_path.open('w', newline='', encoding='utf-8') as f:
            later_rows = (
                [row(f'lat-n-{i}', '2025-04-01', 'SupportedNorth', i) for i in range(20)]
                + [row(f'lat-t-{i}', '2025-04-01', 'TinySeven', i) for i in range(4)]
            )
            out = csv.DictWriter(f, fieldnames=later_rows[0].keys())
            out.writeheader()
            out.writerows(later_rows)
        evaluated = train(self.path, 'rent', later_path=later_path)
        self.assertEqual(evaluated['laterHoldout']['supported'], 20)
        self.assertEqual(evaluated['laterHoldout']['abstained'], 4)
        self.assertEqual(evaluated['laterHoldout']['abstentionReasons'], {'district': 4})
        self.assertEqual(set(evaluated['laterHoldout']['byNeighborhood'].keys()), {'SupportedNorth'})

        with later_path.open('w', newline='', encoding='utf-8') as f:
            later_below = (
                [row(f'lat-n-{i}', '2025-04-01', 'SupportedNorth', i) for i in range(19)]
                + [row(f'lat-t-{i}', '2025-04-01', 'TinySeven', i) for i in range(5)]
            )
            out = csv.DictWriter(f, fieldnames=later_below[0].keys())
            out.writeheader()
            out.writerows(later_below)
        with self.assertRaisesRegex(ValueError, 'Insufficient supported holdout examples'):
            train(self.path, 'rent', later_path=later_path)
