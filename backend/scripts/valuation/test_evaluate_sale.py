import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from evaluate_sale import compare
from train import read_rows


class FrozenSaleTests(unittest.TestCase):
    def test_current_sale_uses_training_slots_through_79_and_ignores_test_prices(self):
        model = dict(kind='sale', asOf='2025-01-01', radius=0.2, calibration=0,
                     training=2, extras={'floor': ['1']},
                     weights={'bias': 0, 'area': 0, 'district:A': 0,
                              'rooms:2': 0, 'condition:new': 0, 'floor:1': 0},
                     segments={'A': dict(minArea=50, maxArea=140, rooms=[2], conditions=['new'])})
        old = [('A', 80, 2, 'new', 80, model['asOf'], 0, {}),
               ('A', 90, 2, 'new', 270, model['asOf'], 79, {}),
               ('A', 110, 2, 'new', 990, model['asOf'], 80, {})]
        new = [('A', 100, 2, 'new', 120, '2025-02-01', 4, {'floor': '1'}),
               ('A', 115, 2, 'new', 150, '2025-02-01', 3, {'floor': 'roof'})]
        report = compare(old, new, model)
        self.assertEqual(report['baselineMaeJod'], 80)
        self.assertEqual(report['supported'], 1)
        self.assertEqual(report['excluded'], {'unsupportedDetail': 1})

    def test_legacy_sales_replay_the_original_split_and_duplicate_rule(self):
        with TemporaryDirectory() as root:
            path = Path(root) / 'sales.csv'
            path.write_text('property_type,price,neighborhood,surface_area,building_age,bedrooms,scraped_at,floor\n'
                            'Apartments for Sale,90000,A,150,1 - 5 years,2,2025-01-01,ground floor\n'
                            'Apartments for Sale,90000,A,150,1 - 5 years,2,2025-01-01,first floor\n')
            current, _ = read_rows(path, 'sale')
            previous, _ = read_rows(path, 'sale', legacy_sale_split=True)
            self.assertEqual(len(current), 2)
            self.assertEqual(len(previous), 1)
            self.assertNotEqual(current[0][6], previous[0][6])
            self.assertEqual(previous[0][7], {})

    def test_no_retraining_or_overlap(self):
        model = dict(kind='sale', asOf='2025-01-01', radius=0.2,
                     weights={'bias': 0, 'area': 0, 'district:A': 0,
                              'rooms:2': 0, 'condition:new': 0},
                     segments={'A': dict(minArea=50, maxArea=140, rooms=[2], conditions=['new'])})
        def row(size, name='A', date='2025-02-01'):
            return (name, size, 2, 'new', 100, date, 0)
        old = [row(80, date=model['asOf'])]
        new = [row(80, 'a'), row(90), row(90), row(110), row(150), row(120, 'B')]
        report = compare(old, new, model)
        self.assertEqual(report['excluded'], dict(developmentOverlap=1, ambiguousProfile=2,
                                                   area=1, district=1))
        self.assertTrue(report['smallSample'])
        self.assertEqual(report['supported'], 1)
        self.assertEqual(report['maeJod'], 10)
        self.assertEqual(report['baselineMaeJod'], 37.5)
        self.assertEqual(report['maeGainJod'], 27.5)
        self.assertNotIn('pairedMaeGainBootstrap95Jod', report)
        with self.assertRaisesRegex(ValueError, 'training count'):
            compare(old, new, dict(model, training=2))
        # Calibration and test prices must never enter the baseline.
        evaluation = [row(i) for i in range(101, 121)]
        calibration = [(*row(i)[:4], 900, model['asOf'], 70) for i in (71, 72)]
        extended = compare(old + calibration, evaluation, model)
        self.assertEqual(extended, compare(old, evaluation, model))
        self.assertEqual(extended['lowerErrorCases'], 20)
        low, high = extended['pairedMaeGainBootstrap95Jod']
        self.assertGreater(low, 0)
        self.assertLess(low, high)
        self.assertEqual(report['intervalCoveragePercent'], 100)
        self.assertNotIn('maeJod', compare(old, [row(80)], model))
        with self.assertRaisesRegex(ValueError, 'later'):
            compare(old, old, model)
