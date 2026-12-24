import csv
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from comparables import DATED, SAMPLE, summarize


class ComparableTests(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.day = '2025-03-01'
        self.area = {('Sweifieh', 2)}
        self.rows = [[self.day, '2025-02-20', 'Yearly', f'{i:064x}', 'Swefieh', 120, 2,
                      'Furnished', 3000 + 120 * i] for i in range(8)]

    def file(self, name, data, header=DATED):
        path = self.folder / name
        with path.open('w', newline='', encoding='utf8') as stream:
            csv.writer(stream).writerows([header, *data])
        return path

    def test_alias_quartiles_per_month_in_fils_and_no_identifiers(self):
        path = self.file('a', self.rows)
        cells, counts = summarize([path, path], self.area)
        self.assertEqual(counts['uniqueAds'], 8)
        self.assertEqual(cells, [dict(asOf=self.day, area='Sweifieh', bedrooms=2, billing='yearly',
                                     count=8, low=267500, mid=285000, high=302500)])
        self.assertFalse(summarize([path], {('Sweifieh', 3)})[0])

    def test_conflicts_and_sparse_cells_excluded(self):
        conflict = self.rows[0][:-1] + [7000]
        for rows in (self.rows[:7], self.rows + [conflict], [conflict] + self.rows):
            self.assertFalse(summarize([self.file('a', rows)], self.area)[0])

    def test_newer_observations_replace_earlier_ones_in_both_orders(self):
        old = self.file('a', self.rows)
        monthly = [['2025-03-02', *r[3:8], 380] for r in self.rows]
        fresh = self.file('b', monthly, SAMPLE)
        for paths in ([old, fresh], [fresh, old]):
            cells, _ = summarize(paths, self.area)
            self.assertEqual(len(cells), 1)
            self.assertEqual(cells[0]['billing'], 'monthly')
            self.assertEqual(cells[0]['mid'], 380000)

    def test_never_pool_different_billing_periods_or_dates(self):
        for field, value in ((2, 'Monthly'), (0, '2025-03-03')):
            rows = [row.copy() for row in self.rows]
            rows[-1][field] = value
            self.assertFalse(summarize([self.file('a', rows)], self.area)[0])
