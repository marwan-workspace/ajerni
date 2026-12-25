import random
import unittest

import early_rent


# C has no rental ads; only its sale price level is known.
SALE = dict(weights={"district:A": 7.0, "district:B": 6.3, "district:C": 7.0},
            segments={n: dict(minArea=60, maxArea=250, rooms=[2]) for n in "ABC"})


class EarlyRentTest(unittest.TestCase):
    def rows(self, n=120):
        rng = random.Random(1)
        out = []
        for i in range(n):
            area, size, furnished = ("A", "B")[i % 2], rng.randint(60, 250), ("furnished", "unfurnished")[i % 3 == 0]
            rent = size * (4 if area == "A" else 2) * (1.2 if furnished == "furnished" else 1) * rng.uniform(.9, 1.1)
            out.append((area, size, 2, furnished, round(rent), "2026-12-23"))
        return out

    def test_beats_the_area_median_and_orders_areas(self):
        model = early_rent.build(self.rows(), SALE, repeats=2)
        self.assertTrue(model["early"])
        self.assertLess(model["metrics"]["maeJod"], model["metrics"]["baselineMaeJod"])
        self.assertLess(model["typicalRadius"], model["radius"])
        a, b = (early_rent.predict(model["weights"], (name, 120, 2, "furnished")) for name in "AB")
        self.assertGreater(a, 1.5 * b)
        unseen = early_rent.predict(model["weights"], ("C", 120, 2, "furnished"))
        self.assertGreater(unseen, b)
        self.assertEqual(sorted(model["segments"]), ["A", "B", "C"])

    def test_refuses_a_tiny_sample(self):
        with self.assertRaises(ValueError):
            early_rent.build(self.rows(50), SALE)


if __name__ == "__main__":
    unittest.main()
