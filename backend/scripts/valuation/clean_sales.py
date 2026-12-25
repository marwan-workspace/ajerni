"""Merge sale-ad CSVs in the trainer's format and clean them with fixed rules.

The rules are set without looking at any model error, so the test ads are not
chosen to flatter the model. Local files only.

    python clean_sales.py --input open-sale.csv --out clean.csv
"""
import argparse
import csv
import re
from collections import Counter

# One spelling per area, shared with the rent index.
ALIASES = {'Al Rabiah': 'Al Rabieh', 'Shmaisani': 'Shmeisani', 'Swefieh': 'Sweifieh',
           'Um Uthaiena': 'Um Uthaina', 'Um El Summaq': 'Um As-Summaq',
           'Jabal Al-Lweibdeh': 'Jabal Al-Weibdeh'}

FIELDS = ['property_type', 'city', 'price', 'neighborhood', 'surface_area',
          'bedrooms', 'building_age', 'scraped_at',
          'floor', 'bathrooms', 'furnished', 'facade', 'outdoor']


def clean(rows):
    counts, kept, seen = Counter(), [], {}
    for r in rows:
        counts['rows'] += 1
        try:
            price = int(r['price'].replace(',', ''))
            area = int(r['surface_area'].removesuffix(' m2'))
            beds = int(r['bedrooms'])
        except (KeyError, ValueError):
            counts['unreadable'] += 1
            continue
        name = ' '.join(r['neighborhood'].split())
        name = ALIASES.get(name, name)
        if r['property_type'] != 'Apartments for Sale' or not r['building_age'].strip() or not name:
            counts['not_a_dated_apartment'] += 1
        elif not (10000 <= price <= 1500000 and 40 <= area <= 500 and 1 <= beds <= 5):
            counts['outside_limits'] += 1
        elif not 150 <= price / area <= 3000:
            counts['price_per_metre_impossible'] += 1
        elif area < 30 * beds:
            counts['too_many_bedrooms_for_size'] += 1
        else:
            # The same home advertised again, often with a slightly different price.
            key = (name.casefold(), area, beds, r['building_age'].strip(),
                   (r.get('floor') or '').strip(), (r.get('bathrooms') or '').strip())
            if any(abs(price - other) <= .03 * other for other in seen.get(key, [])):
                counts['repeat'] += 1
                continue
            seen.setdefault(key, []).append(price)
            counts['kept'] += 1
            kept.append({**{k: (r.get(k) or '').strip() for k in FIELDS},
                         'neighborhood': name, 'city': (r.get('city') or 'Amman').strip()})
    return kept, counts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input', nargs='+', required=True)
    parser.add_argument('--out', required=True)
    args = parser.parse_args()
    rows = []
    for path in args.input:
        with open(path, encoding='utf-8-sig', newline='') as f:
            rows.extend(csv.DictReader(f))
    kept, counts = clean(rows)
    with open(args.out, 'x', encoding='utf-8', newline='') as f:
        out = csv.DictWriter(f, FIELDS)
        out.writeheader()
        out.writerows(kept)
    print(dict(counts))


if __name__ == '__main__':
    main()
