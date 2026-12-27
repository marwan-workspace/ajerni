"""Verify the parent, calibrate on training folds and replay both estimators locally."""
import argparse
import json
import math
from pathlib import Path
import statistics as stats

from audit_inputs import later_sample, paired
from audit_sale import audit, partition, runtime_predictions
from basic_sale import calibrate, detailed_ranges, forms, price, profile_for, query
from train import estimate_jod, read_rows, support, unsupported_reason


def evaluate(parent, profile, rows, fields, medians):
    segments = parent['segments']
    accepted = [r for r in rows if not unsupported_reason(r, segments)]
    inputs = [query(r, fields) for r in accepted]
    old = [estimate_jod(q, parent['weights']) for q in inputs]
    new = [price(profile, segments, q) for q in inputs]
    report = paired(accepted, old, new)
    report['total'] = len(rows)
    report['baselineMaeJod'] = round(stats.mean(abs(medians[r[0]] * r[1] - r[4]) for r in accepted), 2)
    gaps = [abs(math.log(r[4] / p)) for r, p in zip(accepted, new, strict=True)]
    for key in ('radius', 'typicalRadius'):
        name = 'coveragePercent' if key == 'radius' else 'typicalCoveragePercent'
        report[name] = round(100 * stats.mean(g <= profile[key] for g in gaps), 1)
    return report


def evidence(report, *, unchanged=False):
    new, old = report['candidate'], report['current']
    passed = new == old if unchanged else all(new[k] < old[k] for k in ('maeJod', 'mape', 'rmseJod'))
    if report['supported'] < 20 or new['maeJod'] >= report['baselineMaeJod'] or not passed:
        raise ValueError('Insufficient improvement on identical supported forms')
    return dict(maeJod=new['maeJod'], baselineMaeJod=report['baselineMaeJod'],
                testRows=report['total'], supported=report['supported'],
                coveragePercent=report['coveragePercent'],
                typicalCoveragePercent=report['typicalCoveragePercent'])


def verify_runtime(model, training, sample):
    answers = runtime_predictions(model, training, sample, evidence=True)
    for r, answer in zip(sample, answers, strict=True):
        if unsupported_reason(r, model['segments']):
            if answer != dict(status='insufficient_data', mode='sale'):
                raise ValueError('Runtime broadened basic sale support')
            continue
        profile = profile_for(model, r)
        value = price(profile, model['segments'], r)
        metrics = profile['metrics']
        wide, tight = math.exp(profile['radius']), math.exp(profile['typicalRadius'])
        expected = dict(status='estimate', mode='sale', jod=math.floor(value + .5),
                        lowerJod=math.floor(value / wide), upperJod=math.ceil(value * wide),
                        typicalLowerJod=math.floor(value / tight), typicalUpperJod=math.ceil(value * tight),
                        maeJod=metrics['maeJod'], tested=metrics['supported'], totalTestRows=metrics['testRows'],
                        coveragePercent=metrics['coveragePercent'],
                        typicalCoveragePercent=metrics['typicalCoveragePercent'])
        if not answer.get('similarScope') or not expected.items() <= answer.items():
            raise ValueError('Sale runtime and trainer disagree')


def prepare(parent, homes, later=None):
    if any(k in parent for k in ('basicSale', 'partialSale', 'saleRanges')):
        raise ValueError('Start with the original snapshot')
    original = audit(parent, homes)
    training, test = partition(homes)
    medians = {n: stats.median(r[4] / r[1] for r in group)
               for n, group in support(training)[0].items()}
    params = parent['metrics']['trainingValidation']['params']
    model = dict(parent, partialSale={}, saleRanges={})
    report = dict(asListed=original, forms={}, detailed={})
    inputs = list(test)
    for fields in forms():
        key = '+'.join(fields)
        profile, folds = calibrate(training, params, fields)
        sample = [r for r in test if all(f in r[7] for f in fields)]
        score = evaluate(parent, profile, sample, fields, medians)
        profile['metrics'] = evidence(score)
        if fields:
            model['partialSale'][key] = profile
        else:
            model['basicSale'] = profile
        report['forms'][key or 'required'] = dict(score, folds=folds)
        inputs.extend(query(r, fields) for r in sample)
    for fields, profile in detailed_ranges(training, params).items():
        key = '+'.join(fields)
        sample = [r for r in test if all(f in r[7] for f in fields)]
        score = evaluate(parent, dict(profile, weights=parent['weights']), sample, fields, medians)
        profile['metrics'] = evidence(score, unchanged=True)
        model['saleRanges'][key] = profile
        report['detailed'][key] = score
        inputs.extend(query(r, fields) for r in sample)
    verify_runtime(model, training, inputs)
    if later is not None:
        sample = later_sample(later, training + test, parent['asOf'])
        report['later'] = dict(evaluate(parent, model['basicSale'], sample, (), medians),
                               excluded=len(later)-len(sample))
        verify_runtime(model, training, [query(r, ()) for r in sample])
    return model, report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('snapshot', type=Path)
    parser.add_argument('rows', type=Path)
    parser.add_argument('--later', type=Path)
    parser.add_argument('--out', type=Path, help='New local snapshot path, never overwritten')
    args = parser.parse_args()
    snapshot = json.loads(args.snapshot.read_text(encoding='utf-8-sig'))
    homes = json.loads(args.rows.read_text(encoding='utf-8-sig'))
    later = read_rows(args.later, 'sale')[0] if args.later else None
    snapshot['models']['sale'], report = prepare(snapshot['models']['sale'], homes, later)
    raw = json.dumps(snapshot, allow_nan=False, separators=(',', ':')).encode()
    if len(raw) > 450000:
        raise ValueError('Snapshot exceeds local import size')
    if args.out:
        with args.out.open('xb') as stream:
            stream.write(raw)
    print(json.dumps(report, allow_nan=False))
