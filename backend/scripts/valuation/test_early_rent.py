import random
import unittest

import early_rent


# C has no rental ads; only its sale price level is known.
SALE = dict(weights={"district:A": 7.0, "district:B": 6.3, "district:C": 7.0},
            segments={n: dict(minArea=60, maxArea=250, rooms=[2]) for n in "ABC"})


class EarlyRentTest(unittest.TestCase):
    def rows(self, n=200):
        rng = random.Random(1)
        out = []
        for i in range(n):
            area, size, furnished = ("A", "B")[i % 2], rng.randint(60, 250), ("furnished", "unfurnished")[i % 3 == 0]
            rent = size * (4 if area == "A" else 2) * (1.2 if furnished == "furnished" else 1) * rng.uniform(.9, 1.1)
            out.append((area, size, 2, furnished, round(rent), "2026-12-23"))
        return out

    def test_beats_the_area_median_and_orders_areas(self):
        model = early_rent.build(self.rows(), SALE)
        self.assertTrue(model["early"])
        self.assertLess(model["metrics"]["maeJod"], model["metrics"]["baselineMaeJod"])
        self.assertLess(model["typicalRadius"], model["radius"])
        a, b = (early_rent.predict(model["weights"], (name, 120, 2, "furnished")) for name in "AB")
        self.assertGreater(a, 1.5 * b)
        unseen = early_rent.predict(model["weights"], ("C", 120, 2, "furnished"))
        self.assertGreater(unseen, b)
        self.assertEqual(sorted(model["segments"]), ["A", "B", "C"])

    def test_learns_the_floor_from_the_rent_ads(self):
        rows = [r + ("ground" if i % 4 < 2 else "3",) for i, r in enumerate(self.rows())]
        rows = [r[:4] + (round(r[4] * (1.2 if r[6] == "ground" else 1)),) + r[5:] for r in rows]
        model = early_rent.build(rows, SALE)
        self.assertEqual(model["extras"], {"floor": ["3", "ground"]})
        self.assertGreater(model["weights"]["floor:ground"], model["weights"]["floor:3"])

    def test_the_held_back_ads_do_not_touch_the_model(self):
        rows = self.rows()
        changed = [r[:4] + (r[4] * 2,) + r[5:] if early_rent.held_back(r) else r for r in rows]
        a, b = early_rent.build(rows, SALE), early_rent.build(changed, SALE)
        self.assertEqual((a["weights"], a["radius"]), (b["weights"], b["radius"]))
        self.assertNotEqual(a["metrics"]["maeJod"], b["metrics"]["maeJod"])

    def test_refuses_a_tiny_sample(self):
        with self.assertRaises(ValueError):
            early_rent.build(self.rows(50), SALE)


if __name__ == "__main__":
    unittest.main()
