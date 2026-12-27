"""Convert permissioned Amman rental exports to private trainer observations.

Use --template for column names. This utility never opens a network connection.
It writes only validated fields, never a source URL, listing text or contact.
"""
import argparse
import csv
from collections import Counter
from datetime import date, datetime
from decimal import Decimal
from hashlib import sha256
from pathlib import Path
import re
import unicodedata

INPUT = ('property_group_id', 'observed_on', 'permission_record_id', 'city',
         'neighborhood', 'property_type', 'area_sqm', 'bedrooms', 'furnished',
         'rent_amount_jod', 'rent_period', 'price_type', 'lease_duration_months')
ALIASES = {'scraped_at': 'observed_on', 'surface_area': 'area_sqm',
           'price': 'rent_amount_jod', 'rent_frequency': 'rent_period',
           'furnishing': 'furnished', 'district': 'neighborhood'}
PERIODS = {'monthly': 'month', 'month': 'month', 'شهري': 'month', 'شهريا': 'month',
           'yearly': 'year', 'year': 'year', 'annual': 'year', 'سنوي': 'year', 'سنويا': 'year'}
FURNITURE = {'yes': 'yes', 'furnished': 'yes', 'مفروش': 'yes', 'مفروشة': 'yes',
             'no': 'no', 'unfurnished': 'no', 'غير مفروش': 'no', 'غير مفروشة': 'no'}
DIGITS = str.maketrans('٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹٫٬', '01234567890123456789.,')


def clean(value):
    value = unicodedata.normalize('NFKC', value or '').translate(DIGITS)
    return ' '.join(re.sub(r'[\u0640\u064b-\u065f]', '', value).split())


def normalize(record, *, generic_price=False):
    r = {k: clean(record.get(k)) for k in (*INPUT, 'currency')}
    if r['city'].casefold() not in ('amman', 'عمان'):
        raise ValueError('city')
    if r['property_type'].casefold() not in (
        'apartment', 'apartments for rent', 'apartment for rent',
        'شقة للايجار', 'شقة للإيجار', 'شقق للايجار', 'شقق للإيجار'
    ) or r['price_type'].casefold() != 'asking':
        raise ValueError('not_apartment_asking_rent')
    for field in ('permission_record_id', 'property_group_id'):
        if not re.fullmatch('[a-zA-Z0-9][a-zA-Z0-9_-]{0,79}', r[field]):
            raise ValueError('missing_or_invalid_reference')
    try:
        observed = datetime.fromisoformat(r['observed_on']).date()
    except ValueError:
        raise ValueError('observation_date') from None
    if observed > date.today():
        raise ValueError('observation_date')
    period = PERIODS.get(r['rent_period'].casefold())
    duration = r['lease_duration_months']
    if not period or not re.fullmatch('[0-9]{1,3}', duration) or int(duration) < 12:
        raise ValueError('period_or_short_stay')
    furnishing = FURNITURE.get(r['furnished'].casefold())
    if not furnishing:
        raise ValueError('unknown_furnishing')
    area = re.fullmatch(r'([0-9]{2,3})\s*(?:m2|sqm|م2|متر مربع)?', r['area_sqm'], re.I)
    if not area or not 40 <= int(area[1]) <= 500 or not re.fullmatch('[1-5]', r['bedrooms']):
        raise ValueError('size_or_bedrooms')
    district = r['neighborhood']
    # A neighborhood label only. Never recover it from a street address or title.
    if (not 2 <= len(district) <= 60 or not re.fullmatch(
            r"(?:[A-Za-zء-ي][A-Za-zء-ي '\-]*|[1-8](?:st|nd|rd|th) Circle)", district)
            or re.search(r'\b(?:street|road|unit|building|شارع|عمارة|بناية)\b', district, re.I)):
        raise ValueError('neighborhood')
    if (generic_price or r['currency']) and r['currency'].upper() not in ('JOD', 'JD', 'دينار أردني'):
        raise ValueError('currency')
    amount = r['rent_amount_jod']
    if not re.fullmatch(r'(?:[0-9]{1,6}|[0-9]{1,3},[0-9]{3})(?:\.[0-9]{1,3})?', amount):
        raise ValueError('invalid_amount')
    price = Decimal(amount.replace(',', ''))
    monthly = price / (12 if period == 'year' else 1)
    if not 40 <= monthly <= 10000:
        raise ValueError('rent_out_of_range')
    # Both references are tagged by save(). Preserve the original group
    # identity through repeated conversions, including mixed raw/ready input.
    tagged = [bool(re.fullmatch('aj1_[0-9a-f]{64}', r[k]))
              for k in ('property_group_id', 'permission_record_id')]
    if any(tagged) and not all(tagged):
        raise ValueError('mixed_reference_encoding')

    def digest(field):
        if all(tagged):
            return r[field][4:]
        return sha256((field + ':' + r[field]).encode()).hexdigest()
    return dict(property_group_id=digest('property_group_id'), observed_on=observed.isoformat(),
                permission_record_id=digest('permission_record_id'), city='Amman',
                neighborhood=district, property_type='apartment', area_sqm=int(area[1]),
                bedrooms=int(r['bedrooms']), furnished=furnishing,
                rent_amount_jod=format(price.normalize(), 'f'), rent_period=period, price_type='asking',
                lease_duration_months=int(duration))


def annual_quote(row):
    """Compare same-day quotes exactly in JOD without rounding monthly fractions."""
    amount = Decimal(row['rent_amount_jod'])
    annual = amount * (12 if row['rent_period'] == 'month' else 1)
    return dict(row, neighborhood=row['neighborhood'].casefold(),
                rent_period='year', rent_amount_jod=annual)


def collect(paths, limit=None):
    counts = Counter()
    groups = {}
    conflicting = set()
    for path in paths:
        with path.open('r', encoding='utf-8-sig', newline='') as source:
            reader = csv.DictReader(source, strict=True)
            raw = [k.strip().lower() for k in reader.fieldnames or ()]
            names = [ALIASES.get(k, k) for k in raw]
            if len(names) != len(set(names)):
                raise ValueError('Ambiguous or duplicate columns')
            needed = set(INPUT)
            if 'price' in raw:
                needed.add('currency')
            if not needed.issubset(names):
                raise ValueError('Missing rental columns: ' + ', '.join(sorted(needed - set(names))))
            reader.fieldnames = names
            for row in reader:
                counts['read'] += 1
                if None in row:
                    counts['extra_columns'] += 1
                    continue
                try:
                    clean_row = normalize(row, generic_price='price' in raw)
                except ValueError as err:
                    counts[str(err)] += 1
                    continue
                # One group per property across every supplied export. Retain
                # its first observed date even if the newest file came first.
                key = clean_row['property_group_id']
                if key in groups:
                    counts['duplicates'] += 1
                    first = groups[key]
                    if first['observed_on'] < clean_row['observed_on']:
                        continue
                    if first['observed_on'] == clean_row['observed_on']:
                        # File order cannot decide the label, predictors or
                        # permission record for the same apartment and date.
                        if annual_quote(first) != annual_quote(clean_row):
                            conflicting.add(key)
                        elif (clean_row['rent_period'], clean_row['neighborhood']) < (
                                first['rent_period'], first['neighborhood']):
                            groups[key] = clean_row
                        continue
                    # A strictly earlier observation supersedes the entire
                    # previous day, including any conflicting later records.
                    conflicting.discard(key)
                groups[key] = clean_row
    # Legacy exports had no marker. Stop if a digest and its rehash
    # would otherwise count as two independent properties.
    if any(sha256(('property_group_id:' + k).encode()).hexdigest() in groups
           for k in groups):
        raise ValueError('Mixed legacy rental identifiers. Reconvert from the original exports.')
    counts['conflicting_groups'] = len(conflicting)
    rows = sorted((v for k, v in groups.items() if k not in conflicting),
                  key=lambda x: (x['observed_on'], x['property_group_id']))
    # Preserve the first eligible spelling. Never merge approximate aliases.
    names = {}
    for row in rows:
        name = row['neighborhood']
        row['neighborhood'] = names.setdefault(name.casefold(), name)
    counts['eligible'] = len(rows)
    return rows[:limit], counts


def save(path, rows):
    if path.suffix.lower() != '.csv':
        raise ValueError('Choose a new CSV output')
    with path.open('x', newline='', encoding='utf-8-sig') as output:
        writer = csv.DictWriter(output, fieldnames=INPUT)
        writer.writeheader()
        for row in rows:
            writer.writerow(dict(row, property_group_id='aj1_' + row['property_group_id'],
                                 permission_record_id='aj1_' + row['permission_record_id']))


def main(argv=None):
    cli = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    mode = cli.add_mutually_exclusive_group(required=True)
    mode.add_argument('--template', type=Path, help='Create a blank rental CSV')
    mode.add_argument('--input', nargs='+', type=Path, help='Authorized rental CSV exports')
    cli.add_argument('--out', type=Path, help='New private trainer CSV')
    cli.add_argument('--limit', type=int, help='Maximum unique apartments to write')
    opts = cli.parse_args(argv)
    if opts.limit is not None and opts.limit < 1:
        cli.error('Limit must be positive')
    try:
        if opts.template:
            if opts.out or opts.limit:
                cli.error('Use --template by itself')
            save(opts.template, [])
            print('Created an empty rental template')
            return
        rows, counts = collect(opts.input, opts.limit)
        print('Quality report', dict(counts))
        dates = len({r['observed_on'] for r in rows})
        print('Selected', len(rows), 'properties on', dates, 'dates')
        if not rows:
            cli.error('No eligible observations. No output written.')
        if len(rows) < 150 or dates < 3:
            print('Sample only. More independent observations or dates needed for training.')
        if opts.out:
            save(opts.out, rows)
            print('Wrote a new private rental CSV')
    except FileExistsError:
        cli.error('Output already exists. Choose a fresh filename.')
    except (OSError, UnicodeError, csv.Error):
        cli.error('Check local files, encoding and CSV structure')
    except ValueError as exc:
        cli.error(str(exc))


if __name__ == '__main__':
    main()
