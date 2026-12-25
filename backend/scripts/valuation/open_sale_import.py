"""Convert the open JResi-Jordan apartment ads into the sale trainer's CSV.

Source: N. Thalji, JResi-Jordan-2025-2026, doi:10.17632/jc37zs34f5.2, CC BY 4.0.
Local files only. Titles, summaries and lister details are not copied.
"""
import argparse
from collections import Counter
from hashlib import sha256
from pathlib import Path
import csv
import io
import re

SOURCE_SHA256 = 'dbeaebcf29b10cd565ba82753ff9598b63be6156a1ecedf0f26cba374d66918d'
# The publisher gives no date per ad. This is when the file was uploaded.
SOURCE_DATE = '2026-07-26'
FIELDS = ['property_type', 'city', 'price', 'neighborhood', 'surface_area',
          'bedrooms', 'building_age', 'scraped_at',
          'floor', 'bathrooms', 'furnished', 'facade', 'outdoor']
# The ads have no field for this, so it is read from the title and summary.
OUTDOOR = re.compile(r'ترس|تراس|روف|حديقة|\broof|terrace|garden', re.I)


def convert(text):
    counts = Counter()
    rows = []
    for r in csv.DictReader(io.StringIO(text)):
        counts['rows'] += 1
        if r['subcategory'] != 'Apartments for Sale' or r['city'] != 'Amman':
            counts['other_type_or_city'] += 1
            continue
        price = re.fullmatch(r'([\d,]+) JOD', r['price_text'].strip())
        # area_m2 disagrees with the ad text in most rows. surface_area matches it.
        area = re.fullmatch(r'(\d+) meter square', r['surface_area'].strip())
        beds = re.fullmatch(r'([1-5]) Bedrooms?', r['bedrooms'].strip())
        if not price or not area or not beds or not int(area[1]):
            counts['missing'] += 1
            continue
        amount = int(price[1].replace(',', ''))
        # Fixed before any model was scored. Removes deposits and typing errors.
        if not 150 <= amount / int(area[1]) <= 3000:
            counts['implausible_price'] += 1
            continue
        counts['kept'] += 1
        rows.append(dict(property_type=r['subcategory'], city=r['city'], price=str(amount),
                         neighborhood=' '.join(r['neighborhood'].split()),
                         surface_area=f'{area[1]} m2', bedrooms=beds[1],
                         building_age=r['building_age'].strip(), scraped_at=SOURCE_DATE,
                         **{k: (r.get(k) or '').strip() for k in ('floor', 'bathrooms', 'furnished', 'facade')},
                         outdoor='yes' if OUTDOOR.search((r.get('title_list') or '') + ' '
                                                         + (r.get('summary_list') or '')) else 'no'))
    return rows, counts


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    raw = args.source.read_bytes()
    if sha256(raw).hexdigest() != SOURCE_SHA256:
        parser.error('This is not the published residential_for_sale_jordan.csv')
    rows, counts = convert(raw.decode('cp1256'))
    with args.out.open('x', encoding='utf-8', newline='') as f:
        out = csv.DictWriter(f, FIELDS)
        out.writeheader()
        out.writerows(rows)
    print(dict(counts))
