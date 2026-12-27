"""Training-only sale profiles and form-specific range calibration."""
from itertools import combinations
import math
import statistics as stats

import numpy as np

from train import AGES, EXTRAS, TEST_FROM, estimate_jod, fit, sale_slot, support, unsupported_reason

AGE_BANDS = tuple(AGES.values())
DETAILS = tuple(k for k in EXTRAS if k != 'bathrooms')
STEPS = 16


def forms():
    for size in range(len(DETAILS) + 1):
        yield from combinations(DETAILS, size)


def mask(row, fields):
    return {k: row[7][k] for k in fields if k in row[7]}


def query(row, fields):
    return (*row[:4], None, None, None, mask(row, fields))


def curve_key(row):
    return f'{row[0]}|{row[2]}|{row[3]}'


def interpolate(curves, segment, row):
    prices = curves[curve_key(row)]
    lo, hi = segment['minArea'], segment['maxArea']
    if not lo <= row[1] <= hi:
        raise ValueError('No extrapolation outside supported sizes')
    if lo == hi:
        return prices[0]
    position = min(STEPS, STEPS * math.log(row[1] / lo) / math.log(hi / lo))
    i = min(STEPS - 1, int(position))
    return prices[i] + (prices[i + 1] - prices[i]) * (position - i)


def require_training(training):
    if not training or any(r[6] != sale_slot(r[:4]) or r[6] >= TEST_FROM for r in training):
        raise ValueError('Only original training groups may contribute to sale profiles')


def curves_for(training, params):
    require_training(training)
    rows = [(*r[:7], {}) for r in training]
    weights = fit(rows, **params)
    groups, segments = support(rows)
    curves = {}
    for name, g in segments.items():
        local = groups[name]
        # Bound each ad's influence. One neutral observation shrinks sparse matches.
        gaps = np.clip([math.log(r[4] / estimate_jod(r, weights)) for r in local], -.30, .30)
        sizes = np.geomspace(g['minArea'], g['maxArea'], STEPS + 1)
        distance = np.log(sizes[:, None] / np.array([r[1] for r in local]))
        proximity = np.exp(-.5 * (distance / .2) ** 2)
        for beds in g['rooms']:
            for age in g['conditions']:
                similarity = [.7 ** (abs(AGE_BANDS.index(age) - AGE_BANDS.index(r[3])) + (beds != r[2]))
                              for r in local]
                mass = proximity * similarity
                adjustment = (mass @ gaps) / (1 + mass.sum(axis=1))
                prices = np.exp(adjustment) * [estimate_jod((name, float(size), beds, age), weights)
                                                for size in sizes]
                if not np.isfinite(prices).all() or min(prices) < 1:
                    raise ValueError('Invalid sale curve')
                # Store only aggregate fitted prices, never ad-level residuals.
                curves[curve_key((name, None, beds, age))] = np.maximum.accumulate(
                    np.floor(prices + .5)).astype(int).tolist()
    return curves


def fitted(training, fields, params):
    if not fields:
        return dict(curves=curves_for(training, params))
    weights = fit([(*r[:7], mask(r, fields)) for r in training], **params)
    segments = support(training)[1]
    return dict(weights={k: v for k, v in weights.items()
                         if not k.startswith('district:') or k[9:] in segments})


def price(profile, segments, row):
    if 'curves' in profile:
        return interpolate(profile['curves'], segments[row[0]], row)
    return estimate_jod(row, profile['weights'])


def profile_for(model, row):
    if len(row) <= 7 or not row[7]:
        return model.get('basicSale', model)
    key = '+'.join(k for k in EXTRAS if k in row[7])
    if key in model.get('saleRanges', {}):
        return dict(model['saleRanges'][key], weights=model['weights'])
    return model.get('partialSale', {}).get(key, model)


def ranges(gaps):
    gaps.sort()
    typical, radius = (gaps[math.ceil(q * (len(gaps) + 1)) - 1] for q in (.5, .8))
    if not 0 < typical < radius:
        raise ValueError('Invalid calibrated sale ranges')
    return dict(version=1, radius=radius, typicalRadius=typical)


def detailed_ranges(training, params):
    """Keep the full model's point predictions, measure each bathroom form separately."""
    require_training(training)
    gaps = {tuple(k for k in EXTRAS if k == 'bathrooms' or k in fields): [] for fields in forms()}
    for k in range(5):
        learn = [r for r in training if r[6] % 5 != k]
        segments = support(learn)[1]
        weights = fit(learn, **params)
        for r in training:
            if r[6] % 5 != k or unsupported_reason(r, segments):
                continue
            for fields, errors in gaps.items():
                if all(key in r[7] for key in fields):
                    errors.append(abs(math.log(r[4] / estimate_jod(query(r, fields), weights))))
    if any(len(errors) < 50 for errors in gaps.values()):
        raise ValueError('Insufficient detailed range calibration')
    return {fields: ranges(errors) for fields, errors in gaps.items()}


def calibrate(training, params, fields=()):
    """Score the actual interpolator on grouped folds, before opening test labels."""
    require_training(training)
    gaps, folds = [], []
    for k in range(5):
        learn = [r for r in training if r[6] % 5 != k]
        segments = support(learn)[1]
        valid = [r for r in training if r[6] % 5 == k and all(f in r[7] for f in fields)
                 and not unsupported_reason(r, segments)]
        if len(valid) < 5:
            raise ValueError('Insufficient grouped calibration data')
        profile = fitted(learn, fields, params)
        weights = fit(learn, **params)
        old, new = [], []
        for r in valid:
            q = query(r, fields)
            value = price(profile, segments, q)
            gaps.append(abs(math.log(r[4] / value)))
            old.append(abs(estimate_jod(q, weights) - r[4]))
            new.append(abs(value - r[4]))
        folds.append(dict(n=len(new), current=stats.mean(old), candidate=stats.mean(new)))
    if len(gaps) < 50 or any(f['candidate'] >= f['current'] for f in folds):
        raise ValueError('Basic sale fit did not pass all five training folds')
    return dict(**fitted(training, fields, params), **ranges(gaps)), folds
