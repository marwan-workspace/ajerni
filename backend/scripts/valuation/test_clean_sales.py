import unittest

from clean_sales import clean


def ad(**change):
    return {'property_type': 'Apartments for Sale', 'price': '100,000', 'neighborhood': 'Khalda',
            'surface_area': '150 m2', 'bedrooms': '3', 'building_age': '1 - 5 years', **change}


class CleanSalesTest(unittest.TestCase):
    def test_drops_repeats_and_impossible_ads(self):
        kept, counts = clean([ad(), ad(price='101,000'), ad(price='120,000'), ad(price='500'),
                              ad(surface_area='60 m2'), ad(building_age='')])
        self.assertEqual([r['price'] for r in kept], ['100,000', '120,000'])
        self.assertEqual(counts['repeat'], 1)
        self.assertEqual(counts['too_many_bedrooms_for_size'], 1)

    def test_uses_the_rent_index_spelling_of_an_area(self):
        kept, _ = clean([ad(neighborhood='Swefieh')])
        self.assertEqual(kept[0]['neighborhood'], 'Sweifieh')


if __name__ == '__main__':
    unittest.main()
