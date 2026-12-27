"""Replay a frozen 80/20 sale snapshot against its local --rows export.

Build the backend first. Only training advertisements serve as comparables.
No database, model updates, individual predictions or ad details are published.
"""
import argparse
from collections import Counter
import json
import math
from pathlib import Path
import statistics as stats
import subprocess

from train import TEST_FROM, estimate_jod, fit, sale_slot, support, unsupported_reason


def partition(homes):
    training, test = [], []
    for area, size, beds, age, price, extras in homes:
        group = (area, size, beds, age)
        slot = sale_slot(group)
        row = (*group, price, None, slot, extras)
        (training if slot < TEST_FROM else test).append(row)
    return training, test


def runtime_predictions(model, training, test, *, evidence=False):
    payload = dict(model=model, evidence=evidence, training=[[*r[:5], r[7]] for r in training],
                   queries=[[*r[:4], r[7]] for r in test])
    command = ['node', str(Path(__file__).with_name('audit-runtime.mjs'))]
    result = subprocess.run(command, input=json.dumps(payload, allow_nan=False).encode(),
                            stdout=subprocess.PIPE, check=True)
    return json.loads(result.stdout)


def audit(model, homes):
    training, test = partition(homes)
    neighborhoods, segments = support(training)
    expected = model['metrics']
    if (model['kind'] != 'sale' or model['calibration'] != 0 or
            len(training) != model['training'] or len(test) != expected['testRows'] or
            segments != model['segments']):
        raise ValueError('Snapshot and development rows do not match')
    # Check that the published weights are reproducible without any test rows.
    weights = fit(training, **expected['trainingValidation']['params'])
    if (weights.keys() != model['weights'].keys() or
            not all(math.isclose(v, model['weights'][k], rel_tol=1e-7, abs_tol=1e-9)
                    for k, v in weights.items())):
        raise ValueError('Training-only fit differs from snapshot')
    baseline = {n: stats.median(r[4] / r[1] for r in group)
                for n, group in neighborhoods.items()}
    errors, baseline_errors, gaps, percentages = [], [], [], []
    scopes = Counter()
    # Replay the original fit independently. prepare_basic_sale verifies routing
    # and ranges for the additional profiles, including as-listed inputs.
    base = {k: v for k, v in model.items() if k not in ('basicSale', 'partialSale', 'saleRanges')}
    answers = runtime_predictions(base, training, test)
    for r, (rounded, scope) in zip(test, answers, strict=True):
        if unsupported_reason(r, segments):
            if rounded is not None:
                raise ValueError('Runtime returned an unsupported price')
            continue
        estimate = estimate_jod(r, model['weights'])
        if rounded != math.floor(estimate + 0.5) or not scope:
            raise ValueError('Runtime estimate or support differs from trainer')
        scopes[scope] += 1
        errors.append(abs(estimate - r[4]))
        baseline_errors.append(abs(baseline[r[0]] * r[1] - r[4]))
        gaps.append(abs(math.log(r[4] / estimate)))
        percentages.append(errors[-1] / r[4])

    def coverage(radius):
        return round(100 * stats.mean(gap <= radius for gap in gaps), 1)

    metrics = dict(supported=len(errors), testRows=len(test), abstained=len(test)-len(errors),
                   maeJod=round(stats.mean(errors), 2), baselineMaeJod=round(stats.mean(baseline_errors), 2),
                   meanAbsolutePercent=round(100 * stats.mean(percentages), 1),
                   coveragePercent=coverage(model['radius']),
                   typicalCoveragePercent=coverage(model['typicalRadius']))
    for key, value in metrics.items():
        if expected[key] != value:
            raise ValueError(f'Frozen metric differs: {key}')
    return dict(training=len(training), neighborhoods=len(segments), metrics=metrics,
                trainingOnlyComparables=dict(scopes))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('snapshot', type=Path)
    parser.add_argument('rows', type=Path)
    args = parser.parse_args()
    snapshot = json.loads(args.snapshot.read_text(encoding='utf-8-sig'))
    listings = json.loads(args.rows.read_text(encoding='utf-8-sig'))
    print(json.dumps(audit(snapshot['models']['sale'], listings)))
