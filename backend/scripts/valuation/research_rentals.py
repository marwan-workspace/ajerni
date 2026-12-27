"""Audit private Amman apartment captures and join dated provider evidence."""
import argparse
import csv
from datetime import date
import json
from pathlib import Path
import re
from tempfile import TemporaryDirectory

from rental_import import INPUT, collect, save

KEY = ('observation_date', 'advert_hash')
SAMPLE = KEY + ('neighborhood', 'area_sqm', 'bedrooms', 'furnished', 'monthly_asking_jod')
PROOF = KEY + ('property_group_id', 'permission_record_id', 'lease_duration_months')


def read(paths, fields):
    records = {}
    for path in paths:
        with path.open(encoding='utf-8-sig', newline='') as stream:
            reader = csv.DictReader(stream, strict=True)
            if tuple(reader.fieldnames or ()) != fields:
                raise ValueError('Unexpected private CSV header')
            for row in reader:
                if None in row or None in row.values():
                    raise ValueError('Invalid column count')
                day, ad = (row[k] for k in KEY)
                try:
                    observed = date.fromisoformat(day)
                except ValueError:
                    raise ValueError('Invalid date') from None
                if observed.isoformat() != day or observed > date.today():
                    raise ValueError('Invalid date')
                if not re.fullmatch('[a-f0-9]{64}', ad):
                    raise ValueError('Invalid ad digest')
                if records.setdefault((day, ad), row) != row:
                    raise ValueError('Conflicting records for an ad on the same date')
    return records


def check_support(rows, development):
    from train import align_rental_names, read_rows, rental_groups, split_rentals, support, unsupported_reason

    with TemporaryDirectory() as temp:
        path = Path(temp) / 'normalized.csv'
        save(path, rows)
        current, _ = read_rows(path, 'rent')
    original = read_rows(development, 'rent')[0] if development else current
    if len(original) < 150:
        raise ValueError('Development sample requires 150 eligible groups')
    training, calibration, test = split_rentals(original)
    _, segments = support(training)
    sets = {'calibration': calibration, 'test': test}
    if development:
        if min(r[5] for r in current) <= max(r[5] for r in original):
            raise ValueError('Holdout must be strictly later')
        if rental_groups(current) & rental_groups(original):
            raise ValueError('Holdout overlaps development groups')
        sets['later'] = align_rental_names(current, training)
    return {name: sum(unsupported_reason(r, segments) is None for r in sample)
            for name, sample in sets.items()}


def audit(paths, evidence=None, template=None, out=None, development=None):
    samples = read(paths, SAMPLE)
    proofs = read([evidence], PROOF) if evidence else {}
    if proofs.keys() - samples.keys():
        raise ValueError('Evidence outside the selected sample')
    # An untouched template row is missing evidence, never a verified apartment.
    proofs = {key: row for key, row in proofs.items() if any(row[k].strip() for k in PROOF[2:])}
    ad_ids = {ad for _, ad in samples}
    groups = {}
    for (_, ad), proof in proofs.items():
        group = proof['property_group_id']
        if not re.fullmatch('[A-Za-z0-9][A-Za-z0-9_-]{0,79}', group) or group.lower() in ad_ids or group.startswith('aj1_'):
            raise ValueError('Supply a distinct provider apartment ID')
        if groups.setdefault(ad, group) != group:
            raise ValueError('Inconsistent apartment ID for one ad')
    if template:
        with template.open('x', encoding='utf-8-sig', newline='') as stream:
            writer = csv.writer(stream)
            writer.writerow(PROOF)
            for key in sorted(samples):
                writer.writerow((*key, '', '', ''))
    # Reuse all importer filters and earliest-date deduplication across ads.
    with TemporaryDirectory() as temp:
        joined = Path(temp) / 'joined.csv'
        with joined.open('x', encoding='utf-8', newline='') as stream:
            writer = csv.DictWriter(stream, fieldnames=INPUT)
            writer.writeheader()
            for key, proof in proofs.items():
                sample = samples[key]
                writer.writerow({
                    **{field: proof[field] for field in PROOF[2:]},
                    **{field: sample[field] for field in SAMPLE[2:-1]},
                    'observed_on': key[0], 'city': 'Amman', 'property_type': 'apartment',
                    'rent_amount_jod': sample['monthly_asking_jod'], 'rent_period': 'month',
                    'price_type': 'asking',
                })
        rows, counts = collect([joined])
    ads = len(ad_ids)
    dates = len({r['observed_on'] for r in rows})
    report = dict(observations=len(samples), unique_ads=ads, repeat_observations=len(samples)-ads,
                  capture_dates=len({day for day, _ in samples}), eligible_dates=dates,
                  missing_evidence=len(samples)-len(proofs), validation=dict(counts),
                  groups_needed=max(0, (20 if development else 150)-len(rows)),
                  dates_needed=max(0, (1 if development else 3)-dates))
    if not report['groups_needed'] and not report['dates_needed']:
        report['supported'] = check_support(rows, development)
    if out:
        if report['groups_needed'] or report['dates_needed']:
            raise ValueError('Insufficient groups or dates. No training export written')
        if min(report['supported'].values()) < 20:
            raise ValueError('Insufficient supported evaluation groups')
        save(out, rows)
    return report


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    cli.add_argument('--input', nargs='+', type=Path, required=True)
    mode = cli.add_mutually_exclusive_group()
    mode.add_argument('--template', type=Path)
    mode.add_argument('--evidence', type=Path)
    cli.add_argument('--development', type=Path, help='Prior private development CSV for later holdout checks')
    cli.add_argument('--out', type=Path)
    opts = cli.parse_args()
    if opts.out and not opts.evidence:
        cli.error('--out requires --evidence')
    try:
        print(json.dumps(audit(opts.input, opts.evidence, opts.template, opts.out, opts.development), sort_keys=True))
    except (OSError, UnicodeError, csv.Error):
        cli.error('Check private input files and choose a new output path')
    except ValueError as error:
        cli.error(str(error))
