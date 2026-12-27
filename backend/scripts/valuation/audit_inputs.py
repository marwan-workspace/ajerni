"""Offline sale experiments for incomplete forms. Never publish or import a snapshot."""
import argparse
from collections import Counter, defaultdict
import json
import math
from pathlib import Path
import statistics as stats

import numpy as np

from audit_sale import partition
from evaluate_sale import profile
from train import estimate_jod, fit, read_rows, support, unsupported_reason


def masked(row, scenario):
    details = row[7]
    if scenario == 'required':
        details = {}
    elif scenario == 'noBathrooms':
        details = {k: v for k, v in details.items() if k != 'bathrooms'}
    elif scenario != 'asListed':
        raise ValueError('Unknown form scenario')
    return (*row[:4], None, *row[5:7], dict(details))


def paired(rows, current, candidate):
    """Compare the same rows. Bootstrap whole profiles so repeated ads stay together."""
    def score(prices):
        if not all(math.isfinite(p) and p > 0 for p in prices):
            raise ValueError('Invalid prediction')
        errors = [abs(p - r[4]) for p, r in zip(prices, rows, strict=True)]
        return errors, dict(maeJod=round(stats.mean(errors), 2),
                            medianJod=round(stats.median(errors), 2),
                            rmseJod=round(math.sqrt(stats.mean(e*e for e in errors)), 2),
                            mape=round(100 * stats.mean(e/r[4] for e, r in zip(errors, rows)), 2))

    if not rows:
        raise ValueError('No supported examples')
    old, before = score(current)
    new, after = score(candidate)
    groups = defaultdict(list)
    for row, a, b in zip(rows, old, new):
        groups[profile(row)].append(a-b)
    report = dict(supported=len(rows), profiles=len(groups), current=before, candidate=after,
                  gainJod=round(stats.mean(old) - stats.mean(new), 2))
    if len(groups) >= 20:
        totals = np.array([(sum(v), len(v)) for v in groups.values()])
        rng = np.random.default_rng(82)
        draws = []
        for _ in range(40):
            picks = rng.integers(len(groups), size=(100, len(groups)))
            sums = totals[picks].sum(axis=1)
            draws.extend(sums[:, 0] / sums[:, 1])
        report['gain95Jod'] = np.quantile(draws, [.025, .975]).round(2).tolist()
    return report


def score_sample(rows, segments, weights, scenario, predict):
    accepted, reasons = [], Counter()
    current, proposed = [], []
    for r in rows:
        reason = unsupported_reason(r, segments)
        if reason:
            reasons[reason] += 1
            continue
        query = masked(r, scenario)
        current.append(estimate_jod(query, weights))
        proposed.append(float(predict(query)))
        accepted.append(r)
    return dict(paired(accepted, current, proposed), total=len(rows), abstentions=dict(reasons))


def later_sample(rows, original, as_of):
    """Apply the exclusion rules of evaluate_sale to a required-fields-only sample."""
    if not rows or min(r[5] for r in rows) <= as_of:
        raise ValueError('Expected strictly later sale observations')
    seen = {profile(r) for r in original}
    counts = Counter(map(profile, rows))
    return [r for r in rows if profile(r) not in seen and counts[profile(r)] == 1]


def experiment(model, homes, later=None):
    training, test = partition(homes)
    segments = support(training)[1]
    metrics = model['metrics']
    params = metrics['trainingValidation']['params']
    base = fit(training, **params)
    if (model['kind'] != 'sale' or model['calibration'] != 0 or
            model['training'] != len(training) or metrics['testRows'] != len(test) or
            model['segments'] != segments or model['weights'].keys() != base.keys() or
            any(not math.isclose(x, model['weights'][k], rel_tol=1e-7, abs_tol=1e-9)
                for k, x in base.items())):
        raise ValueError('Inconsistent frozen sale inputs')
    result = {}
    for scenario in ('required', 'noBathrooms'):
        # Hold hyperparameters fixed and learn from the same fields the user supplies.
        learn = [(*r[:7], masked(r, scenario)[7]) for r in training]
        candidate = fit(learn, **params)

        def predict(query):
            return estimate_jod(query, candidate)

        result[scenario] = score_sample(test, segments, base, scenario, predict)
        if scenario == 'required' and later is not None:
            sample = later_sample(later, training + test, model['asOf'])
            result['laterRequired'] = dict(score_sample(sample, segments, base, scenario, predict),
                                           excludedProfiles=len(later)-len(sample))
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('snapshot', type=Path)
    parser.add_argument('rows', type=Path)
    parser.add_argument('--later', type=Path)
    args = parser.parse_args()
    snapshot = json.loads(args.snapshot.read_text(encoding='utf-8-sig'))
    listings = json.loads(args.rows.read_text(encoding='utf-8-sig'))
    more = read_rows(args.later, 'sale')[0] if args.later else None
    print(json.dumps(experiment(snapshot['models']['sale'], listings, more), allow_nan=False))
