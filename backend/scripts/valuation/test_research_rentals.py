import csv
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from research_rentals import audit, SAMPLE, PROOF
from rental_import import collect


class ResearchTests(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.output = self.root / 'private.csv'
        self.ads = [(f'2025-01-0{1 if i < 100 else 2 if i < 125 else 3}', f'{i:064x}', 'Khalda', 100, 2, 'yes', 350)
                    for i in range(150)]
        self.proofs = [(day, ad, f'group{i}', 'permission', 12)
                       for i, (day, ad, *_) in enumerate(self.ads)]

    def write(self, fields, rows):
        path = self.root / ('ads.csv' if fields == SAMPLE else 'proof.csv')
        with path.open('w', newline='', encoding='utf8') as f:
            csv.writer(f).writerows([fields, *rows])
        return path

    def run_audit(self, **kw):
        return audit([self.write(SAMPLE, self.ads)], self.write(PROOF, self.proofs), **kw)

    def test_no_evidence_and_repeated_capture(self):
        self.ads.append(('2025-01-04', *self.ads[0][1:]))
        path = self.write(SAMPLE, self.ads)
        summary = audit([path, path], template=self.output)
        self.assertEqual(summary['repeat_observations'], 1)
        self.assertEqual(summary['missing_evidence'], 151)
        self.assertEqual(summary['validation']['eligible'], 0)
        self.assertNotIn('Khalda', self.output.read_text(encoding='utf-8-sig'))
        with self.assertRaises(FileExistsError):
            audit([path], template=self.output)

    def test_multiple_ads_one_property_and_short_stay(self):
        self.proofs[1] = (*self.proofs[1][:2], *self.proofs[0][2:])
        self.proofs[2] = (*self.proofs[2][:-1], 11)
        self.assertEqual(self.run_audit()['groups_needed'], 2)
        with self.assertRaises(ValueError):
            self.run_audit(out=self.output)
        self.assertFalse(self.output.exists())

    def test_blank_template_rows_remain_missing_and_cannot_be_exported(self):
        self.proofs[1] = (*self.proofs[1][:2], '', '', '')
        result = self.run_audit()
        self.assertEqual(result['missing_evidence'], 1)
        self.assertEqual(result['validation']['eligible'], 149)
        with self.assertRaisesRegex(ValueError, 'Insufficient groups'):
            self.run_audit(out=self.output)
        self.assertFalse(self.output.exists())

    def test_case_variants_do_not_split_a_supported_area(self):
        self.ads[100:] = [(day, ad, 'KHALDA', *fields) for day, ad, _, *fields in self.ads[100:]]
        result = self.run_audit(out=self.output)
        self.assertEqual(result['supported'], {'calibration': 25, 'test': 25})
        self.assertEqual({r['neighborhood'] for r in collect([self.output])[0]}, {'Khalda'})
        self.ads = [('2025-03-01', ad, 'khalda', *fields) for day, ad, _, *fields in self.ads[:20]]
        self.proofs = [(day, ad, f'later{i}', 'permission', 12)
                       for i, (day, ad, *_) in enumerate(self.ads)]
        self.assertEqual(self.run_audit(development=self.output)['supported']['later'], 20)

    def test_single_date_cannot_export(self):
        self.ads = [('2025-01-01', *row[1:]) for row in self.ads]
        self.proofs = [('2025-01-01', *row[1:]) for row in self.proofs]
        with self.assertRaises(ValueError):
            self.run_audit(out=self.output)
        self.assertFalse(self.output.exists())

    def test_conflicting_evidence_and_ad_as_group(self):
        self.proofs.append((*self.proofs[0][:2], 'other', 'permission', 12))
        with self.assertRaises(ValueError):
            self.run_audit()
        self.proofs.pop()
        self.proofs[0] = (*self.proofs[0][:2], self.ads[1][1], 'permission', 12)
        with self.assertRaises(ValueError):
            self.run_audit()

    def test_later_holdout_requires_independent_supported_groups(self):
        self.run_audit(out=self.output)
        self.ads = [('2025-02-01', *row[1:]) for row in self.ads[:20]]
        self.proofs = [('2025-02-01', *row[1:]) for row in self.proofs[:20]]
        with self.assertRaisesRegex(ValueError, 'overlap'):
            self.run_audit(development=self.output)
        self.proofs = [(day, ad, 'later' + group, ref, months)
                       for day, ad, group, ref, months in self.proofs]
        later = self.root / 'later.csv'
        original = self.ads[0]
        self.ads[0] = (*original[:2], 'Other', *original[3:])
        with self.assertRaisesRegex(ValueError, 'supported'):
            self.run_audit(development=self.output, out=later)
        self.assertFalse(later.exists())
        self.ads[0] = original
        report = self.run_audit(development=self.output, out=later)
        self.assertEqual(report['supported'], {'calibration': 25, 'test': 25, 'later': 20})

    def test_private_export_reimports_without_source_keys(self):
        self.run_audit(out=self.output)
        rows, _ = collect([self.output])
        self.assertEqual(len(rows), 150)
        text = self.output.read_text(encoding='utf-8-sig')
        self.assertNotIn(self.ads[0][1], text)
        self.assertNotIn('group0', text)
        self.assertNotIn(',permission,', text)
