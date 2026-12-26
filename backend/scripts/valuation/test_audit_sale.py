import json
from types import SimpleNamespace
import unittest
from unittest.mock import patch

from audit_sale import audit, partition, runtime_predictions
from train import fit, support


class SnapshotAuditTests(unittest.TestCase):
    def setUp(self):
        self.homes = [['Sample', size, 2, 'new', size * 500, {}]
                      for size in range(75, 200)]
        self.training, self.test = partition(self.homes)

    @patch('audit_sale.subprocess.run')
    def test_runtime_receives_no_test_prices_or_test_comparables(self, run):
        run.return_value = SimpleNamespace(stdout=b'[]')
        runtime_predictions({}, self.training, self.test)
        payload = json.loads(run.call_args.kwargs['input'])
        training = {tuple(r[:4]) for r in payload['training']}
        queries = {tuple(r[:4]) for r in payload['queries']}
        self.assertTrue(training and queries)
        self.assertFalse(training & queries)
        self.assertTrue(all(len(q) == 5 and q[4] == {} for q in payload['queries']))

    @patch('audit_sale.runtime_predictions')
    def test_audit_rejects_changed_weights_and_runtime_abstentions(self, runtime):
        model = dict(kind='sale', calibration=0, training=len(self.training),
                     segments=support(self.training)[1], weights=fit(self.training),
                     metrics=dict(testRows=len(self.test), trainingValidation={'params': {}}))
        runtime.return_value = [[None, None] for _ in self.test]
        with self.assertRaisesRegex(ValueError, 'Runtime estimate'):
            audit(model, self.homes)
        model['weights']['bias'] += 0.5
        with self.assertRaisesRegex(ValueError, 'Training-only'):
            audit(model, self.homes)
