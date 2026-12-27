"""Score an already frozen sale fit on later ads. Only aggregate output is printed."""
import argparse
from collections import Counter
from pathlib import Path
import math
import random
import statistics as stats
import json

from basic_sale import price as predict_price, profile_for
from train import TEST_FROM, read_rows, unsupported_reason


def profile(row):
    return (row[0].casefold(), *row[1:4])


def legacy_split(model):
    # The 80/20 trainer calibrates inside the training folds. Older snapshots
    # reserve a separate calibration partition and use different group slots.
    return model.get('calibration') != 0


def paired_baseline(differences):
    # Resample matched errors together. Positive values favor the frozen fit.
    rng = random.Random(82)
    draws = sorted(stats.mean(rng.choices(differences, k=len(differences))) for _ in range(2000))
    return [round(draws[i], 2) for i in (49, 1949)]


def compare(original, new, model):
    if not new or not original or model['kind'] != 'sale':
        raise ValueError('Expected original and later apartment sale observations')
    if max(r[5] for r in original) != model['asOf'] or min(r[5] for r in new) <= model['asOf']:
        raise ValueError('Expected matching development dates and a strictly later sample')
    cutoff = 65 if legacy_split(model) else TEST_FROM
    training = [r for r in original if 0 <= r[6] < cutoff]
    if model.get('training', len(training)) != len(training):
        raise ValueError('Development training count differs from snapshot')
    districts = {}
    for r in training:
        districts.setdefault(r[0], []).append(r[4] / r[1])
    medians = {name: stats.median(values) for name, values in districts.items()}
    baseline = []
    seen = {profile(r) for r in original}
    counts = Counter(map(profile, new))
    reasons = Counter()
    errors, ratios, covered = [], [], 0
    for r in new:
        if profile(r) in seen:
            reasons['developmentOverlap'] += 1
            continue
        if counts[profile(r)] != 1:
            reasons['ambiguousProfile'] += 1
            continue
        reason = unsupported_reason(r, model['segments'])
        if reason:
            reasons[reason] += 1
            continue
        if len(r) > 7 and any(value not in model.get('extras', {}).get(key, ())
                              for key, value in r[7].items()):
            reasons['unsupportedDetail'] += 1
            continue
        if r[0] not in medians:
            raise ValueError('Supported neighborhood missing from training data')
        baseline.append(abs(medians[r[0]] * r[1] - r[4]))
        fitted = profile_for(model, r)
        estimate = predict_price(fitted, model['segments'], r)
        price = r[4]
        errors.append(abs(estimate - price))
        ratios.append(errors[-1] / price)
        covered += abs(math.log(estimate / price)) <= fitted['radius']
    result = dict(rows=len(new), supported=len(errors), excluded=dict(reasons),
                  smallSample=len(errors) < 20)
    if errors:
        deltas = [b - e for b, e in zip(baseline, errors)]
        if len(errors) >= 20:
            result['pairedMaeGainBootstrap95Jod'] = paired_baseline(deltas)
        result.update(baselineMaeJod=round(stats.mean(baseline), 2),
                      maeGainJod=round(stats.mean(deltas), 2),
                      lowerErrorCases=sum(d > 0 for d in deltas),
                      maeJod=round(stats.mean(errors), 2),
                      medianAbsoluteErrorJod=round(stats.median(errors), 2),
                      rmseJod=round(math.sqrt(stats.mean(e * e for e in errors)), 2),
                      meanAbsolutePercent=round(100 * stats.mean(ratios), 1),
                      intervalCoveragePercent=round(100 * covered / len(errors), 1))
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('snapshot', type=Path)
    parser.add_argument('development', type=Path)
    parser.add_argument('later', type=Path)
    args = parser.parse_args()
    model = json.loads(args.snapshot.read_text(encoding='utf8'))['models']['sale']
    legacy = legacy_split(model)
    original, _ = read_rows(args.development, 'sale', legacy_sale_split=legacy)
    later, quality = read_rows(args.later, 'sale', legacy_sale_split=legacy)
    print(json.dumps(dict(inputCounts=quality, result=compare(original, later, model))))
