"""Prepare local, aggregate-only Amman asking ranges. Never training data."""
import argparse
import csv
import json
import re
from collections import Counter, defaultdict
from datetime import date
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path
from statistics import median, quantiles

from research_rentals import SAMPLE

DATED = ('captured_on', 'displayed_date', 'billing_period', 'advert_hash',
         'neighborhood', 'area_sqm', 'bedrooms', 'furnished', 'asking_jod_per_period')
ALIASES = {'Al Rabiah': 'Al Rabieh', 'Shmaisani': 'Shmeisani', 'Swefieh': 'Sweifieh',
           'Um Uthaiena': 'Um Uthaina', 'Um El Summaq': 'Um As-Summaq',
           'Jabal Al-Lweibdeh': 'Jabal Al-Weibdeh'}


def summarize(paths, approved):
    ads = {}
    conflicts = set()
    tally = Counter()
    for path in paths:
        with path.open(encoding='utf-8-sig', newline='') as stream:
            reader = csv.DictReader(stream, strict=True)
            fields = tuple(reader.fieldnames or ())
            if fields not in (SAMPLE, DATED):
                raise ValueError('Unexpected research capture format')
            for r in reader:
                tally['read'] += 1
                if None in r or None in r.values():
                    raise ValueError('Malformed row')
                day = r.get('captured_on') or r.get('observation_date')
                if not day or date.fromisoformat(day).isoformat() != day or date.fromisoformat(day) > date.today():
                    raise ValueError('Invalid capture date')
                if fields == DATED and date.fromisoformat(r['displayed_date']) > date.fromisoformat(day):
                    raise ValueError('Ad date after capture')
                ad = r['advert_hash']
                if not re.fullmatch('[0-9a-f]{64}', ad):
                    raise ValueError('Invalid ad key')
                name = ALIASES.get(r['neighborhood'], r['neighborhood'])
                billing = r.get('billing_period', 'Monthly').lower()
                amount = r.get('asking_jod_per_period', r.get('monthly_asking_jod'))
                if billing not in ('monthly', 'yearly') or not re.fullmatch(r'[0-9]{1,6}(\.[0-9]{1,3})?', amount):
                    raise ValueError('Invalid period or amount')
                price = Decimal(amount) / (12 if billing == 'yearly' else 1)
                entry = (day, name, int(r['bedrooms']), billing, price, int(r['area_sqm']), r['furnished'])
                prior = ads.get(ad)
                if prior and prior[0] == day and entry != prior:
                    conflicts.add(ad)
                if not prior or day > prior[0]:
                    conflicts.discard(ad)
                    ads[ad] = entry
    groups = defaultdict(list)
    for key, (day, name, beds, billing, price, size, furnishing) in ads.items():
        if key in conflicts:
            continue
        if (name, beds) not in approved or not 40 <= size <= 500 or not 40 <= price <= 10000:
            tally['outside'] += 1
            continue
        groups[day, name, beds, billing].append(price)
    result = []
    for (day, name, beds, billing), prices in sorted(groups.items(), reverse=True):
        if len(prices) < 8:
            continue
        low, _, high = quantiles(prices, n=4, method='inclusive')
        def fils(v):
            return int((v * 1000).quantize(Decimal(1), rounding=ROUND_HALF_UP))
        result.append(dict(asOf=day, area=name, bedrooms=beds, billing=billing, count=len(prices),
                           low=fils(low), mid=fils(median(prices)), high=fils(high)))
    tally.update(dict(uniqueAds=len(ads), conflicts=len(conflicts), groups=len(result),
                      reportedAds=sum(x['count'] for x in result)))
    return result, dict(tally)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--input', type=Path, nargs='+', required=True)
    cli.add_argument('--snapshot', type=Path, required=True, help='Existing trusted local valuation snapshot')
    cli.add_argument('--out', type=Path, required=True)
    opts = cli.parse_args()
    index = json.loads(opts.snapshot.read_text(encoding='utf-8-sig'))['index']
    eligible = {(x['area'], x['bedrooms']) for x in index['entries'] if x['count'] >= 8}
    ranges, counts = summarize(opts.input, eligible)
    print(counts)
    if not ranges:
        cli.error('No reportable groups')
    with opts.out.open('x', encoding='utf8') as stream:
        json.dump(ranges, stream, ensure_ascii=False)
