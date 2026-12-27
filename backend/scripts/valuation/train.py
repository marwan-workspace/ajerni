"""Local only. Learn log asking price/m² with partial pooling by neighborhood.
No URLs, raw records, contact details or exact addresses leave the trainer.
"""
import argparse
from collections import Counter, defaultdict
from datetime import date, datetime
from hashlib import sha256
from pathlib import Path
import csv
import json
import math
import re
import statistics as stats

import numpy as np

from rental_import import clean, collect

AGES = {'0 - 11 months': 'new', '1 - 5 years': '1-5', '6 - 9 years': '6-9',
        '10 - 19 years': '10-19', '20+ years': '20+'}
# Optional sale details. A missing or unknown value adds nothing to the estimate.
FLOORS = {'basement floor': 'basement', 'semi ground floor': 'semi-ground', 'ground floor': 'ground',
          'first floor': '1', 'second floor': '2', 'third floor': '3', 'fourth floor': '4+',
          'fifth floor': '4+', 'sixth floor': '4+', 'seventh floor': '4+', 'eighth floor': '4+',
          'ninth floor': '4+', 'more than 10 floors': '4+', 'last floor with roof': 'roof'}
FURNISHED = {'furnished': 'yes', 'semi furnished': 'semi', 'unfurnished': 'no'}
FACING = {'northern': 'north', 'southern': 'south', 'eastern': 'east', 'western': 'west',
          'northeast': 'northeast', 'northwest': 'northwest', 'southeast': 'southeast',
          'southwest': 'southwest'}
TEST_FROM = 80  # sale group slots from here up are the unseen 20%
EXTRAS = ('floor', 'bathrooms', 'furnished', 'facing', 'outdoor')


def sale_slot(group, *, legacy=False):
    prefix = '' if legacy else 'gp1-8020:'
    return int(sha256((prefix + repr(group)).encode()).hexdigest(), 16) % 100


def sale_extras(r):
    def text(key):
        return ' '.join((r.get(key) or '').split()).casefold()
    baths = text('bathrooms')
    number = re.match(r'(?:more than )?([1-9])', baths)
    values = dict(floor=FLOORS.get(text('floor')),
                  bathrooms='1' if baths == 'one bathroom' else str(min(int(number[1]), 5)) if number else None,
                  furnished=FURNISHED.get(text('furnished')), facing=FACING.get(text('facade')),
                  outdoor=text('outdoor') if text('outdoor') in ('yes', 'no') else None)
    return {k: v for k, v in values.items() if v}


def read_rows(path, kind, *, legacy_sale_split=False):
    if kind == 'rent':
        # The trainer may also be called directly. Validate and deduplicate
        # before splitting, even when the file did not pass through the CLI.
        properties, counts = collect([path])
        counts['rows'] = counts.pop('read', 0)
        counts['duplicate'] = counts.pop('duplicates', 0)
        rows = []
        for r in properties:
            price = float(r['rent_amount_jod']) / (12 if r['rent_period'] == 'year' else 1)
            condition = 'furnished' if r['furnished'] == 'yes' else 'unfurnished'
            rows.append((r['neighborhood'], r['area_sqm'], r['bedrooms'], condition,
                         price, r['observed_on'], r['property_group_id']))
        return rows, counts
    if kind != 'sale':
        raise ValueError('Expected sale or rent')
    counts = Counter()
    rows = []
    seen = set()
    names = {}
    with path.open(encoding='utf-8-sig', newline='') as f:
        reader = csv.DictReader(f)
        needed = {'property_type', 'price', 'neighborhood', 'surface_area',
                  'building_age', 'bedrooms', 'scraped_at'}
        if not needed.issubset(reader.fieldnames or []):
            raise ValueError(f'Wrong input for {kind}. Missing {sorted(needed-set(reader.fieldnames or []))}')
        if len(set(reader.fieldnames)) != len(reader.fieldnames):
            raise ValueError('Duplicate sale column')
        for r in reader:
            counts['rows'] += 1
            try:
                if r['property_type'] != 'Apartments for Sale':
                    counts['other_type'] += 1
                    continue
                if (None in r or clean(r.get('city', 'Amman')).casefold() not in ('amman', 'عمان')
                        or clean(r.get('currency', 'JOD')).upper() not in ('JOD', 'JD', 'دينار أردني')):
                    raise ValueError()
                if not re.fullmatch(r'(?:[0-9]{1,3}(?:,[0-9]{3})+|[0-9]+)', r['price']):
                    raise ValueError()
                price = int(r['price'].replace(',', ''))
                area = int(r['surface_area'].removesuffix(' m2'))
                feature = AGES[r['building_age']]
                day = datetime.fromisoformat(r['scraped_at']).date()
                if day > date.today():
                    raise ValueError()
                beds = int(r['bedrooms'])
                name = clean(r['neighborhood'])
                if (re.search(r'[@:/\\]|\d{4}|\b(?:unit|building|عمارة|بناية)\b', name, re.I)
                        or (re.search(r'\d', name) and re.search(r'\b(?:street|road|شارع)\b', name, re.I))):
                    raise ValueError()
                if not name or len(name) > 60 or not 1 <= beds <= 5 or not 40 <= area <= 500:
                    raise ValueError()
                if not 10000 <= price <= 1500000:
                    raise ValueError()
            except (ValueError, KeyError, TypeError, AttributeError):
                counts['missing_or_outside_scope'] += 1
                continue
            name = names.setdefault(name.casefold(), name)
            # Frozen older sale snapshots used no optional attributes and
            # grouped duplicates without a floor. Never use this for new fits.
            extras = {} if legacy_sale_split else sale_extras(r)
            key = (name, beds, area, feature, price, extras.get('floor'))
            if key in seen:
                counts['duplicate'] += 1
                continue
            seen.add(key)
            # Keep similar listings together across holdouts. Dates here are observation dates.
            group = (name, area, beds, feature)
            slot = sale_slot(group, legacy=legacy_sale_split)
            rows.append((name, area, beds, feature, price, day.isoformat(), slot, extras))
    return rows, counts


def features(row):
    name, area, beds, feature = row[:4]
    extras = row[7] if len(row) > 7 else {}
    size = math.log(area / 150)
    return {'bias': 1, 'area': size, 'district:' + name: 1,
            'rooms:' + str(beds): 1, 'condition:' + feature: 1,
            # A listed size that includes a terrace or garden is worth less per extra metre.
            **({'outdoorSize': size} if extras.get('outdoor') == 'yes' else {}),
            **{k + ':' + v: 1 for k, v in extras.items()}}


def fit(rows, *, robust=True, shrinkage=1.5, cutoff=0.18, area_weight=False):
    labels = sorted({k for row in rows for k in features(row)})
    x = np.array([[v.get(k, 0) for k in labels] for v in map(features, rows)])
    y = np.log([r[4] / r[1] for r in rows])
    # Penalize sparse categories. Huber weighting bounds the influence of atypical residuals.
    penalty = np.diag([0 if k == 'bias' else shrinkage for k in labels])
    base = np.array([r[1] / 150 for r in rows]) if area_weight else np.ones(len(y))
    weights = base
    for _ in range(12 if robust else 1):
        xtw = x.T * weights
        coef = np.linalg.solve(xtw @ x + penalty, xtw @ y)
        weights = base * cutoff / np.maximum(cutoff, np.abs(x @ coef - y))
    weights = dict(zip(labels, coef.tolist()))
    # Centre each optional detail, so leaving it out means "average", not "unrecorded".
    for key in EXTRAS:
        values = [key + ':' + r[7][key] for r in rows if len(r) > 7 and key in r[7]]
        if values:
            mean = sum(weights[v] for v in values) / len(values)
            weights.update({v: weights[v] - mean for v in set(values)})
            weights['bias'] += mean
    return weights


def split_rentals(rows):
    # Select boundaries using dates and row counts only, never model errors.
    # Keep every observation from a given day in the same partition.
    rows = sorted(rows, key=lambda r: r[5])
    n = len(rows)
    cuts = [i for i in range(100, n - 19) if rows[i - 1][5] != rows[i][5]]
    if not cuts or cuts[-1] - cuts[0] < 20:
        raise ValueError('Insufficient training examples or distinct dates for rental holdouts')

    # Keep the existing 65% and 82% cuts where feasible. Otherwise take
    # the earliest later date that leaves enough rows on both sides.
    def boundary(options, target):
        return max((i for i in options if i <= target), default=options[0])

    first = boundary([i for i in cuts if i <= cuts[-1] - 20], int(n * .65))
    second = boundary([i for i in cuts if i >= first + 20], int(n * .82))
    return rows[:first], rows[first:second], rows[second:]


def summarize(errors, total, radius):
    return dict(testRows=total, supported=len(errors), abstained=total - len(errors),
                maeJod=round(stats.mean(r[0] for r in errors), 2),
                medianAbsoluteErrorJod=round(stats.median(r[0] for r in errors), 2),
                rmseJod=round(math.sqrt(stats.mean(r[0] ** 2 for r in errors)), 2),
                baselineMaeJod=round(stats.mean(r[1] for r in errors), 2),
                ridgeMaeJod=round(stats.mean(r[5] for r in errors), 2),
                meanAbsolutePercent=round(100 * stats.mean(r[3] for r in errors), 1),
                medianAbsolutePercent=round(100 * stats.median(r[3] for r in errors), 1),
                coveragePercent=round(100 * stats.mean(r[2] <= radius for r in errors), 1))


def rental_groups(rows):
    # A prepared CSV has already hashed its identifiers once. Catch re-use
    # even if one partition came from the original and one from the converter.
    groups = {r[6] for r in rows}
    return groups | {sha256(('property_group_id:' + key).encode()).hexdigest()
                     for key in groups}


def align_rental_names(rows, training):
    names = {r[0].casefold(): r[0] for r in training}
    return [(names.get(r[0].casefold(), r[0]), *r[1:]) for r in rows]


def support(training):
    neighborhoods = defaultdict(list)
    for r in training:
        neighborhoods[r[0]].append(r)
    segments = {}
    for name, group in neighborhoods.items():
        sizes = [r[1] for r in group]
        if len(group) >= 8:
            segments[name] = dict(count=len(group), minArea=min(sizes), maxArea=max(sizes),
                                  rooms=sorted(set(r[2] for r in group)),
                                  conditions=sorted(set(r[3] for r in group)))
    return neighborhoods, segments


def unsupported_reason(row, segments):
    name, area, beds, feature = row[:4]
    segment = segments.get(name)
    if not segment:
        return 'district'
    if not segment['minArea'] <= area <= segment['maxArea']:
        return 'area'
    if beds not in segment['rooms']:
        return 'rooms'
    if feature not in segment['conditions']:
        return 'condition'
    return None


def estimate_jod(row, weights):
    return row[1] * math.exp(sum(weights.get(k, 0) * v if k == 'outdoorSize' or k.split(':')[0] in EXTRAS else weights[k] * v
                                for k, v in features(row).items()))


def select_sale_fit(training):
    # Group slots 0-79 are exclusively training. Duplicate feature groups
    # therefore cannot cross a fold boundary, even at different asking prices.
    if any(not 0 <= r[6] < TEST_FROM for r in training):
        raise ValueError('Sale selection requires training slots only')
    candidates = [(penalty, delta, weighted)
                  for penalty in (1.5, 0.25, 6.0)
                  for delta in (0.18, 0.08)
                  for weighted in (False, True)]
    errors = [[] for _ in candidates]
    counts = []
    for fold in range(5):
        learn = [r for r in training if r[6] % 5 != fold]
        _, segments = support(learn)
        valid = [r for r in training if r[6] % 5 == fold and not unsupported_reason(r, segments)]
        counts.append(len(valid))
        if not valid:
            continue
        for (penalty, delta, weighted), losses in zip(candidates, errors):
            fitted = fit(learn, shrinkage=penalty, cutoff=delta, area_weight=weighted)
            losses.extend(abs(estimate_jod(r, fitted) - r[4]) for r in valid)
    # Predeclare a conservative fallback for sparse validation data.
    usable = min(counts) >= 5 and sum(counts) >= 50
    scores = [stats.mean(losses) for losses in errors] if usable else []
    best = min(range(len(scores)), key=scores.__getitem__) if usable else 0
    penalty, delta, weighted = candidates[best]
    params = dict(shrinkage=penalty, cutoff=delta, area_weight=weighted)
    return params, dict(foldSupport=counts, candidates=len(candidates), params=params,
                        defaultMaeJod=round(scores[0], 2) if usable else None,
                        selectedMaeJod=round(scores[best], 2) if usable else None)


def train(path, kind, *, later_path=None):
    rows, counts = read_rows(path, kind)
    if len(rows) < 150:
        raise ValueError('Too few eligible observations for separate training and evaluation')
    if kind == 'rent':
        splits = split_rentals(rows)
    else:
        # 80% to learn from, 20% kept back and scored once. Sale ranges are
        # calibrated by cross-checking inside the 80%.
        splits = [[r for r in rows if r[6] < TEST_FROM], [], [r for r in rows if r[6] >= TEST_FROM]]
    training, calibration, test = splits
    if len(training) < 100:
        raise ValueError('Insufficient training examples or distinct dates')
    params, selection = select_sale_fit(training) if kind == 'sale' else ({}, None)
    weights = fit(training, **params)
    # Fixed comparator only. Never select coefficients from the holdout.
    ridge = fit(training, robust=False)
    neighborhoods, segments = support(training)
    median_sqm = {name: stats.median(v[4] / v[1] for v in neighborhoods[name])
                  for name in segments}

    def evaluate(sample, weights=weights, segments=segments, ridge=ridge, medians=median_sqm, need=20):
        results = []
        abstentions = Counter()
        for r in sample:
            name, area, beds, feature, price = r[:5]
            reason = unsupported_reason(r, segments)
            if reason:
                abstentions[reason] += 1
                continue
            estimate = estimate_jod(r, weights)
            comparator = estimate_jod(r, ridge)
            baseline = area * medians[name]
            results.append((abs(estimate - price), abs(baseline - price),
                            abs(math.log(price / estimate)), abs(estimate - price) / price, name,
                            abs(comparator - price)))
        if len(results) < need:
            raise ValueError('Insufficient supported holdout examples')
        return results, dict(abstentions)
    if kind == 'rent':
        cal, _ = evaluate(calibration)
    else:
        # Every training ad is scored by a model that did not see it.
        cal = []
        for fold in range(5):
            learn = [r for r in training if r[6] % 5 != fold]
            groups, offered_here = support(learn)
            cal.extend(evaluate([r for r in training if r[6] % 5 == fold],
                                fit(learn, **params), offered_here, fit(learn, robust=False),
                                {n: stats.median(v[4] / v[1] for v in groups[n]) for n in offered_here},
                                need=0)[0])
        if len(cal) < 20:
            raise ValueError('Insufficient supported calibration examples')
    radius = sorted(r[2] for r in cal)[math.ceil(0.8 * (len(cal) + 1)) - 1]
    # A tighter "likely" range that about half of comparable ads fall inside.
    typical = sorted(r[2] for r in cal)[math.ceil(0.5 * (len(cal) + 1)) - 1]
    def report(sample):
        errors, reasons = evaluate(sample)
        metrics = summarize(errors, len(sample), radius)
        metrics['typicalCoveragePercent'] = summarize(errors, len(sample), typical)['coveragePercent']
        metrics['abstentionReasons'] = reasons
        totals = Counter(row[0] for row in sample)
        grouped = defaultdict(list)
        for row in errors:
            grouped[row[4]].append(row)
        # Suppress small cells and unsupported district names.
        metrics['byNeighborhood'] = {
            name: summarize(group, totals[name], radius)
            for name, group in grouped.items() if len(group) >= 8
        }
        return metrics

    metrics = report(test)
    if selection:
        metrics['trainingValidation'] = selection
    metrics['calibrationUsed'] = len(cal)
    model = dict(kind=kind, fromDate=min(r[5] for r in rows), asOf=max(r[5] for r in rows),
                 observationDates=len({r[5] for r in rows}),
                 training=len(training), calibration=len(calibration), counts=dict(counts),
                 metrics=metrics, radius=radius, weights=weights, segments=segments)
    if kind == 'sale':
        # Offer only values seen often enough in training.
        seen = Counter((k, v) for r in training for k, v in r[7].items())
        offered = {k: sorted(v for (key, v), n in seen.items() if key == k and n >= 8) for k in EXTRAS}
        model['extras'] = {k: v for k, v in offered.items() if v}
        model['typicalRadius'] = typical
    if later_path is not None:
        if kind != 'rent':
            raise ValueError('Only a rental model accepts a later rental holdout')
        later, _ = read_rows(later_path, 'rent')
        if not later or min(r[5] for r in later) <= model['asOf']:
            raise ValueError('Expected an independent later observation period')
        if rental_groups(later) & rental_groups(rows):
            raise ValueError('Property overlap between development and later holdout')
        later = align_rental_names(later, training)
        model['laterHoldout'] = dict(report(later), fromDate=min(r[5] for r in later),
                                     asOf=max(r[5] for r in later))
    return model


def benchmarks(path):
    d = json.loads(path.read_text(encoding='utf-8-sig'))
    if d['meta']['licence'] != 'CC BY 4.0 (attribution required)' or d['meta']['name'] != 'Dawarna Rent Index':
        raise ValueError('Unexpected reference or attribution')
    snapshot = date.fromisoformat(d['meta']['snapshot_date'])
    if snapshot > date.today():
        raise ValueError('Future rent index date')
    entries, seen = [], set()
    for a in d['areas']:
        name = a.get('name')
        if not isinstance(name, str) or not clean(name) or len(clean(name)) > 60:
            raise ValueError('Invalid rent index area')
        name = clean(name)
        for beds in (1, 2, 3):
            price, n = a.get(f'rent_{beds}bed'), a.get(f'n_rent_{beds}bed')
            if price is None:
                continue
            if (type(price) not in (int, float) or not 0 < price <= 10000 or
                    type(n) is not int or n < 0):
                raise ValueError('Invalid rent index price or count')
            key = name.casefold(), beds
            if key in seen:
                raise ValueError('Duplicate rent index cell')
            seen.add(key)
            if n >= 8:
                entries.append(dict(area=name, bedrooms=beds, median=price, count=n))
    return dict(asOf=snapshot.isoformat(), entries=entries)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--sale', type=Path, help='Amman apartment sale asking prices in JOD only')
    parser.add_argument('--rent', type=Path, help='Authorized long term apartment rental observations')
    parser.add_argument('--rent-holdout', type=Path, help='Separate later rental CSV for acceptance')
    parser.add_argument('--index', type=Path, help='Dawarna attributed aggregate JSON')
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--rows', type=Path, help='Also write the sale listings for similar-home matching')
    args = parser.parse_args()
    if args.rows:
        args.rows.write_text(json.dumps([[*r[:5], r[7]] for r in read_rows(args.sale, 'sale')[0]],
                                        allow_nan=False, separators=(',', ':')), encoding='utf-8')
    if bool(args.rent) != bool(args.rent_holdout):
        parser.error('Supply --rent and --rent-holdout together for export')
    result = dict(schema=1, models={})
    for purpose in ('sale', 'rent'):
        if path := getattr(args, purpose):
            model = train(path, purpose, later_path=args.rent_holdout if purpose == 'rent' else None)
            for key in ('metrics', 'laterHoldout'):
                if key in model:
                    scores = model[key]
                    print(purpose, key, {k: v for k, v in scores.items() if k != 'byNeighborhood'},
                          'districts', len(model['segments']))
                    if scores['maeJod'] >= scores['baselineMaeJod']:
                        raise ValueError('Holdout MAE did not beat the price per square metre baseline')
            result['models'][purpose] = model
    if args.index:
        result['index'] = benchmarks(args.index)
    if not result['models'] and not result.get('index'):
        parser.error('Supply a model source or a rent index')
    args.out.write_text(json.dumps(result, allow_nan=False, separators=(',', ':')), encoding='utf-8')
