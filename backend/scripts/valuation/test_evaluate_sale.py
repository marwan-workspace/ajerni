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
        self.assertEqual(report['intervalCoveragePercent'], 100)
        self.assertNotIn('maeJod', compare(old, [row(80)], model))
        with self.assertRaisesRegex(ValueError, 'later'):
            compare(old, old, model)
