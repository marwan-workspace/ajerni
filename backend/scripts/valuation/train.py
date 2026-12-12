"""Local only. Learn log asking price/m² with partial pooling by neighborhood.
No URLs, raw records, contact details or exact addresses leave the trainer.
"""
import argparse
from collections import Counter, defaultdict
from datetime import date
from hashlib import sha256
from pathlib import Path
import csv
import json
import math
import re
import statistics as stats

import numpy as np

AGES = {'0 - 11 months': 'new', '1 - 5 years': '1-5', '6 - 9 years': '6-9',
        '10 - 19 years': '10-19', '20+ years': '20+'}


def read_rows(path, kind):
    counts = Counter()
    rows = []
    seen = set()
    with path.open(encoding='utf-8-sig', newline='') as f:
        reader = csv.DictReader(f)
        needed = ({'property_type', 'price', 'neighborhood', 'surface_area',
                   'building_age', 'bedrooms', 'scraped_at'} if kind == 'sale' else
                  {'property_group_id', 'observed_on', 'permission_record_id', 'city',
                   'neighborhood', 'property_type', 'area_sqm', 'bedrooms',
                   'furnished', 'rent_amount_jod', 'rent_period', 'price_type', 'lease_duration_months'})
        if not needed.issubset(reader.fieldnames or []):
            raise ValueError(f'Wrong input for {kind}. Missing {sorted(needed-set(reader.fieldnames or []))}')
        for r in reader:
            counts['rows'] += 1
            try:
                if kind == 'sale':
                    if r['property_type'] != 'Apartments for Sale':
                        counts['other_type'] += 1
                        continue
                    if not re.fullmatch(r'(?:[0-9]{1,3}(?:,[0-9]{3})+|[0-9]+)', r['price']):
                        raise ValueError()
                    price = int(r['price'].replace(',', ''))
                    area = int(r['surface_area'].removesuffix(' m2'))
                    feature = AGES[r['building_age']]
                    day = date.fromisoformat(r['scraped_at'][:10])
                else:
                    if (r['city'].casefold() != 'amman' or r['property_type'] != 'apartment'
                            or r['price_type'] != 'asking' or not r['permission_record_id'].strip()
                            or not r['property_group_id'].strip() or int(r['lease_duration_months']) < 12):
                        raise ValueError()
                    price = float(r['rent_amount_jod']) / {'month': 1, 'year': 12}[r['rent_period']]
                    area = int(r['area_sqm'])
                    feature = {'yes': 'furnished', 'no': 'unfurnished'}[r['furnished']]
                    day = date.fromisoformat(r['observed_on'])
                beds = int(r['bedrooms'])
                name = ' '.join(r['neighborhood'].split())
                if not name or len(name) > 60 or not 1 <= beds <= 5 or not 40 <= area <= 500:
                    raise ValueError()
                if not (10000 <= price <= 1500000 if kind == 'sale' else 40 <= price <= 10000):
                    raise ValueError()
            except (ValueError, KeyError, TypeError, AttributeError):
                counts['missing_or_outside_scope'] += 1
                continue
            key = (name, beds, area, feature, price) if kind == 'sale' else r['property_group_id'].strip()
            if key in seen:
                counts['duplicate'] += 1
                continue
            seen.add(key)
            # Keep similar listings together across holdouts. Dates here are observation dates.
            group = (name, area, beds, feature) if kind == 'sale' else key
            slot = int(sha256(repr(group).encode()).hexdigest(), 16) % 100
            rows.append((name, area, beds, feature, price, day.isoformat(), slot))
    return rows, counts


def features(row):
    name, area, beds, feature = row[:4]
    return {'bias': 1, 'area': math.log(area / 150), 'district:' + name: 1,
            'rooms:' + str(beds): 1, 'condition:' + feature: 1}


def fit(rows):
    labels = sorted({k for row in rows for k in features(row)})
    x = np.array([[v.get(k, 0) for k in labels] for v in map(features, rows)])
    y = np.log([r[4] / r[1] for r in rows])
    # Penalize sparse categories. Clip influence of atypical residuals at 0.18 log units.
    penalty = np.diag([0 if k == 'bias' else 1.5 for k in labels])
    weights = np.ones(len(y))
    for _ in range(12):
        xtw = x.T * weights
        coef = np.linalg.solve(xtw @ x + penalty, xtw @ y)
        weights = 0.18 / np.maximum(0.18, np.abs(x @ coef - y))
    return dict(zip(labels, coef.tolist()))


def train(path, kind):
    rows, counts = read_rows(path, kind)
    if len(rows) < 150:
        raise ValueError('Too few eligible observations for separate training and evaluation')
    if kind == 'rent':
        rows.sort(key=lambda r: r[5])
        d1, d2 = (rows[int(len(rows) * p)][5] for p in (.65, .82))
        splits = [[r for r in rows if test(r[5])] for test in (
            lambda d: d < d1, lambda d: d1 <= d < d2, lambda d: d >= d2)]
    else:
        splits = [[r for r in rows if lo <= r[6] < hi] for lo, hi in ((0, 65), (65, 82), (82, 100))]
    training, calibration, test = splits
    if len(training) < 100:
        raise ValueError('Insufficient training examples or distinct dates')
    weights = fit(training)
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
    def evaluate(sample):
        results = []
        for r in sample:
            name, area, beds, feature, price = r[:5]
            s = segments.get(name)
            if (not s or not s['minArea'] <= area <= s['maxArea']
                    or beds not in s['rooms'] or feature not in s['conditions']):
                continue
            estimate = area * math.exp(sum(weights[k] * v for k, v in features(r).items()))
            baseline = area * stats.median(v[4] / v[1] for v in neighborhoods[name])
            results.append((abs(estimate - price), abs(baseline - price),
                            abs(math.log(price / estimate)), abs(estimate - price) / price))
        if len(results) < 20:
            raise ValueError('Insufficient supported holdout examples')
        return results
    cal = evaluate(calibration)
    radius = sorted(r[2] for r in cal)[math.ceil(0.8 * (len(cal) + 1)) - 1]
    holdout = evaluate(test)
    metrics = dict(testRows=len(test), supported=len(holdout), calibrationUsed=len(cal),
                   maeJod=round(stats.mean(r[0] for r in holdout), 2),
                   baselineMaeJod=round(stats.mean(r[1] for r in holdout), 2),
                   medianAbsolutePercent=round(100 * stats.median(r[3] for r in holdout), 1),
                   coveragePercent=round(100 * stats.mean(r[2] <= radius for r in holdout), 1))
    return dict(kind=kind, fromDate=min(r[5] for r in rows), asOf=max(r[5] for r in rows),
                training=len(training), calibration=len(calibration), counts=dict(counts),
                metrics=metrics, radius=radius, weights=weights, segments=segments)


def benchmarks(path):
    d = json.loads(path.read_text(encoding='utf-8-sig'))
    if d['meta']['licence'] != 'CC BY 4.0 (attribution required)' or d['meta']['name'] != 'Dawarna Rent Index':
        raise ValueError('Unexpected reference or attribution')
    entries = []
    for a in d['areas']:
        for beds in (1, 2, 3):
            price, n = a.get(f'rent_{beds}bed'), a.get(f'n_rent_{beds}bed')
            if price and 0 < price <= 10000 and n >= 8:
                entries.append(dict(area=a['name'], bedrooms=beds, median=price, count=n))
    return dict(asOf=date.fromisoformat(d['meta']['snapshot_date']).isoformat(), entries=entries)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--sale', type=Path, help='Amman apartment sale asking prices in JOD only')
    parser.add_argument('--rent', type=Path, help='Authorized long term apartment rental observations')
    parser.add_argument('--index', type=Path, help='Dawarna attributed aggregate JSON')
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    result = dict(schema=1, models={})
    for purpose in ('sale', 'rent'):
        if path := getattr(args, purpose):
            model = train(path, purpose)
            print(purpose, {k: v for k, v in model.items() if k not in ('weights', 'segments')},
                  'districts', len(model['segments']))
            if model['metrics']['maeJod'] >= model['metrics']['baselineMaeJod']:
                raise ValueError('Holdout MAE did not beat the price per square metre baseline')
            result['models'][purpose] = model
    if args.index:
        result['index'] = benchmarks(args.index)
    if not result['models'] and not result.get('index'):
        parser.error('Supply a model source or a rent index')
    args.out.write_text(json.dumps(result, allow_nan=False, separators=(',', ':')), encoding='utf-8')
