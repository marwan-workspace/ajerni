import unittest
from evaluate_sale import compare


class FrozenSaleTests(unittest.TestCase):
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
