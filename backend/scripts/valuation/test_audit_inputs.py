import unittest

from audit_inputs import experiment, later_sample, masked, paired, score_sample
from audit_sale import partition
from train import fit, support


class InputAuditTests(unittest.TestCase):
    def setUp(self):
        self.homes = [['Sample', size, 2, 'new', 400 * size,
                       {'bathrooms': '2', 'floor': '1'}] for size in range(75, 200)]
        self.training, self.test = partition(self.homes)
        self.model = dict(kind='sale', calibration=0, training=len(self.training),
                          asOf='2025-01-01', weights=fit(self.training),
                          segments=support(self.training)[1],
                          metrics=dict(testRows=len(self.test), trainingValidation={'params': {}}))

    def test_candidate_never_sees_price_or_hidden_attributes(self):
        for scenario, details in [('required', {}), ('noBathrooms', {'floor': '1'})]:
            def predict(row):
                self.assertIsNone(row[4])
                self.assertEqual(row[7], details)
                return 400 * row[1]

            sample = self.test + [('Other', *self.test[0][1:])]
            result = score_sample(sample, self.model['segments'], self.model['weights'],
                                  scenario, predict)
            self.assertEqual(result['candidate']['maeJod'], 0)
            self.assertEqual(result['abstentions']['district'], 1)
            self.assertIn('bathrooms', self.test[0][7])
        with self.assertRaises(ValueError):
            masked(self.training[0], 'unknown')

    def test_paired_interval_groups_duplicate_ads_and_rejects_invalid_outputs(self):
        rows = self.training * 2
        prices = [r[4] for r in rows]
        result = paired(rows, [v+5 for v in prices], prices)
        self.assertEqual(result['profiles'], len(self.training))
        self.assertEqual(result['gain95Jod'], [5, 5])
        for bad in (prices[:-1], [float('nan')] * len(rows), [0] * len(rows)):
            with self.assertRaises(ValueError):
                paired(rows, prices, bad)

    def test_later_overlap_and_ambiguous_profiles_excluded(self):
        row = self.training[0]
        later = (*row[:5], '2025-02-03', *row[6:])
        fresh = ('Another', *later[1:])
        duplicate = ('New', *later[1:])
        sample = [later, fresh, duplicate, ('NEW', *duplicate[1:])]
        self.assertEqual(later_sample(sample, self.training, '2025-01-01'), [fresh])
        with self.assertRaises(ValueError):
            later_sample(sample, self.training, later[5])

    def test_replay_detects_training_mismatch(self):
        results = experiment(self.model, self.homes)
        self.assertEqual(set(results), {'required', 'noBathrooms'})
        self.model['weights']['bias'] += .1
        with self.assertRaisesRegex(ValueError, 'Inconsistent'):
            experiment(self.model, self.homes)
