import csv
import io
import tempfile
import unittest
from pathlib import Path

from open_sale_import import FIELDS, convert
from train import read_rows


class OpenSaleImportTests(unittest.TestCase):
    def test_uses_the_advertised_area_and_drops_unusable_ads(self):
        good = dict(price_text='92,000 JOD', area_m2='235', city='Amman', neighborhood=' Khalda ',
                    bedrooms='3 Bedrooms', surface_area='165 meter square',
                    building_age='1 - 5 years', subcategory='Apartments for Sale',
                    title_list='Private title with a terrace')
        rows = [good, dict(good, city='Irbid'), dict(good, subcategory='Villas for Sale'),
                dict(good, bedrooms='More Than 6 Bedrooms'), dict(good, price_text=''),
                dict(good, surface_area='0 meter square'), dict(good, price_text='12,000 JOD'),
                dict(good, price_text='920,000 JOD')]
        source = io.StringIO()
        out = csv.DictWriter(source, good)
        out.writeheader()
        out.writerows(rows)
        kept, counts = convert(source.getvalue())
        self.assertEqual(counts, dict(rows=8, other_type_or_city=2, missing=3,
                                      implausible_price=2, kept=1))
        self.assertEqual(list(kept[0]), FIELDS)
        self.assertEqual(kept[0]['outdoor'], 'yes')
        self.assertNotIn('Private title', str(kept))
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'sale.csv'
            with path.open('w', encoding='utf-8', newline='') as f:
                out = csv.DictWriter(f, FIELDS)
                out.writeheader()
                out.writerows(kept)
            parsed, _ = read_rows(path, 'sale')
        self.assertEqual(parsed[0][:6], ('Khalda', 165, 3, '1-5', 92000, '2026-07-26'))


if __name__ == '__main__':
    unittest.main()
