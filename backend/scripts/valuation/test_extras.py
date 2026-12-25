import math
import unittest

from train import features, fit, sale_extras


class SaleExtrasTests(unittest.TestCase):
    def test_listing_text_becomes_known_values_only(self):
        self.assertEqual(sale_extras(dict(floor='Ground Floor', bathrooms='More Than 6 Bathrooms',
                                          furnished='Semi Furnished', facade='Western', outdoor='yes')),
                         dict(floor='ground', bathrooms='5', furnished='semi', facing='west', outdoor='yes'))
        self.assertEqual(sale_extras(dict(floor='', bathrooms='One Bathroom', facade='Corner')),
                         dict(bathrooms='1'))

    def test_leaving_a_detail_blank_means_the_average(self):
        rows = [('A', 150, 3, 'new', 150 * price, '2026-07-26', i, {'floor': floor} if floor else {})
                for i, (floor, price) in enumerate([('ground', 600), ('3', 500), (None, 550)] * 20)]
        weights = fit(rows)
        self.assertGreater(weights['floor:ground'], 0)
        self.assertAlmostEqual(weights['floor:ground'] + weights['floor:3'], 0, places=9)

    def test_outdoor_space_changes_what_each_listed_metre_is_worth(self):
        row = ('A', 300, 3, 'new', 1, '2026-07-26', 0, {'outdoor': 'yes'})
        self.assertAlmostEqual(features(row)['outdoorSize'], math.log(2))
        self.assertNotIn('outdoorSize', features(row[:7] + ({'outdoor': 'no'},)))


if __name__ == '__main__':
    unittest.main()
