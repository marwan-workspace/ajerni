"""Run with python -B -m unittest discover -s backend/scripts/valuation."""
import csv
import tempfile
import unittest
from pathlib import Path

from train import read_rows, train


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
        later = [dict(r, observed_on='2026-01-01',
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
