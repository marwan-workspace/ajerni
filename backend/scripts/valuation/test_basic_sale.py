import math
import unittest
from unittest.mock import patch

from audit_sale import partition
from basic_sale import (calibrate, curve_key, curves_for, detailed_ranges, forms, interpolate, price,
                        profile_for, query)
from evaluate_sale import compare
from prepare_basic_sale import evaluate, evidence, verify_runtime
from train import fit, support


class BasicSaleTests(unittest.TestCase):
    def setUp(self):
        homes = [['Sample', size, 2, 'new',
                  int(400 * size * (.8 if size < 140 else 1.4) + size % 9 * 900),
                  {'bathrooms': '1' if size < 140 else '3', 'floor': 'ground' if size % 2 else '1'}]
                 for size in range(70, 250)]
        self.training, self.test = partition(homes)
        self.parent = dict(weights=fit(self.training), segments=support(self.training)[1])

    def test_training_only_and_monotone_including_boundaries(self):
        with self.assertRaisesRegex(ValueError, 'training groups'):
            calibrate(self.training + self.test, {})
        with self.assertRaisesRegex(ValueError, 'training groups'):
            detailed_ranges(self.training + self.test, {})
        with self.assertRaisesRegex(ValueError, 'training groups'):
            curves_for([(*self.test[0][:6], 0, {})], {})
        curves = curves_for(self.training, {})
        changed = [(*r[:7], {'floor': 'roof'}) for r in self.training]
        self.assertEqual(curves_for(changed, {}), curves)
        seg = self.parent['segments']['Sample']
        row = query(self.test[0], ())
        self.assertEqual(row[4:], (None, None, None, {}))
        knots = curves[curve_key(row)]
        self.assertEqual(len(knots), 17)

        def at(n):
            return interpolate(curves, seg, (row[0], n, *row[2:]))

        prices = [at(n) for n in range(seg['minArea'], seg['maxArea'] + 1)]
        self.assertEqual(prices, sorted(prices))
        self.assertEqual((prices[0], prices[-1]), (knots[0], knots[-1]))
        with self.assertRaises(ValueError):
            at(seg['maxArea'] + 1)
        seg['maxArea'] = seg['minArea']
        self.assertEqual(at(seg['minArea']), knots[0])

    def test_mask_routing_preserves_bathroom_forms_and_old_snapshots(self):
        model = dict(self.parent, basicSale={}, partialSale={})
        self.assertEqual(len(list(forms())), 16)
        for fields in forms():
            details = dict.fromkeys(reversed(fields), '1')
            q = (*self.test[0][:7], details)
            if fields:
                model['partialSale']['+'.join(fields)] = {}
            self.assertIsNot(profile_for(model, q), model)
            self.assertIs(profile_for(self.parent, q), self.parent)
            details['bathrooms'] = '2'
            self.assertIs(profile_for(model, q), model)

    def test_bathroom_ranges_keep_full_weights_and_mask_for_calibration(self):
        training = [(*r[:7], dict(r[7], furnished='no', outdoor='yes', facing='east'))
                    for r in self.training]
        by_form = detailed_ranges(training, {})
        self.assertEqual(len(by_form), 16)
        model = dict(self.parent, saleRanges={'+'.join(k): v for k, v in by_form.items()})
        for fields, profile in by_form.items():
            selected = profile_for(model, query(training[0], fields))
            self.assertIs(selected['weights'], self.parent['weights'])
            self.assertEqual(selected['radius'], profile['radius'])
            self.assertGreater(selected['radius'], selected['typicalRadius'])
        with self.assertRaisesRegex(ValueError, 'Insufficient'):
            detailed_ranges(self.training, {})

    def test_separate_calibration_and_promotion_gates(self):
        for fields in [(), ('floor',)]:
            profile, folds = calibrate(self.training, {}, fields)
            self.assertEqual(len(folds), 5)
            self.assertTrue(all(f['candidate'] < f['current'] for f in folds))
            self.assertTrue(0 < profile['typicalRadius'] < profile['radius'])
            if fields:
                self.assertFalse(any(k.startswith('bathrooms:') for k in profile['weights']))
            report = evaluate(self.parent, profile, self.test, fields, {'Sample': 400})
            self.assertEqual(evidence(report)['testRows'], len(self.test))
            for invalid in [dict(supported=19), dict(baselineMaeJod=0),
                            dict(candidate=report['current'])]:
                with self.assertRaisesRegex(ValueError, 'Insufficient'):
                    evidence(dict(report, **invalid))

    @patch('prepare_basic_sale.runtime_predictions')
    def test_replay_refuses_wrong_prices_or_expanded_coverage(self, runtime):
        profile, _ = calibrate(self.training, {})
        profile['metrics'] = dict(maeJod=1000, supported=30, testRows=32,
                                  coveragePercent=80, typicalCoveragePercent=50)
        model = dict(self.parent, basicSale=profile)
        row = query(self.training[0], ())
        p = price(profile, model['segments'], row)
        wide, tight = math.exp(profile['radius']), math.exp(profile['typicalRadius'])
        unknown = ('Other', *row[1:])
        answer = dict(status='estimate', mode='sale', jod=math.floor(p+.5), similarScope='close',
                      lowerJod=math.floor(p/wide), upperJod=math.ceil(p*wide),
                      typicalLowerJod=math.floor(p/tight), typicalUpperJod=math.ceil(p*tight),
                      maeJod=1000, tested=30, totalTestRows=32, coveragePercent=80,
                      typicalCoveragePercent=50)
        empty = dict(status='insufficient_data', mode='sale')
        runtime.return_value = [answer, empty]
        verify_runtime(model, self.training, [row, unknown])
        for rows in [[dict(answer, jod=0), empty], [dict(answer, lowerJod=0), empty],
                     [dict(answer, tested=1), empty], [answer, answer]]:
            runtime.return_value = rows
            with self.assertRaises(ValueError):
                verify_runtime(model, self.training, [row, unknown])

    def test_later_replay_uses_the_same_curve_and_range(self):
        profile, _ = calibrate(self.training, {})
        model = dict(self.parent, basicSale=profile, kind='sale', asOf='2025-01-01', radius=.001)
        old = [(*r[:5], model['asOf'], *r[6:]) for r in self.training]
        r = self.test[0]
        expected = price(profile, model['segments'], r)
        later = [(*r[:4], expected * 1.05, '2025-02-01', r[6], {})]
        report = compare(old, later, model)
        self.assertEqual(report['maeJod'], round(expected * .05, 2))
        self.assertEqual(report['intervalCoveragePercent'], 100)
