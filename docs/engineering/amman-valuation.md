# Amman apartment asking prices

Issue [#82](https://github.com/marwan-workspace/ajerni/issues/82) · FR-11 and AI-04 · research in the signed-in account screen. The order of existing rental screens stays intact. Owner and renter roles may use the same non-personal estimates.

## Run locally

From the repository root, load the Desktop SDK paths with `. ./tool/desktop.ps1`. Install the training dependency in an isolated environment if needed. The running API and app do not require Python. See the [demo guide](gp1-rehearsal.md) for Docker, SDKs and the two terminals. Never upload a listing file, snapshot, test credentials or model weights to GitHub. Get permission for each data use before deployment.

```powershell
python -m pip install -r backend/scripts/valuation/requirements.txt
python -B -m unittest discover -s backend/scripts/valuation
node backend/scripts/local.mjs start
python backend/scripts/valuation/train.py --sale "$salesCsv" --index "$indexJson" --out .ajerni-tools/market.json
node backend/scripts/valuation/import-local.mjs .ajerni-tools/market.json
npm --prefix backend run build
node backend/scripts/local.mjs api --with-demo-signing --with-demo-identity --with-demo-ownership
```

Supply paths to authorized inputs. The importer only targets the named disposable PostgreSQL container. Migration 054 creates a private versioned JSONB snapshot with a single active revision. Only the backend service role may invoke the fixed read function. Authentication runs before model access. Import uses the local database administrator and a transaction. To restore, import a prior reviewed artifact. Each import replaces the active selection across all modes. Missing evidence returns an empty list or insufficient data.

GET /api/v1/valuation/areas lists supported areas and input bounds. POST /api/v1/valuation/estimate requires mode, neighborhood and bedrooms. A model also requires areaSqm and condition. The service never infers rent from a sale. The reference mode is a monthly asking median by area and bedroom count. Give attribution to [Dawarna Rent Index, October 2026](https://dawarna.com/market/rent-index/) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The app selects reported rental fields and shows no price for missing cells. Use the [publisher JSON](https://dawarna.com/data/rent-index.json) for the index input.

## Inputs and limits

For sales, use an Amman-only JOD export with property_type, price, neighborhood, surface_area, bedrooms, building_age and scraped_at. Only completed apartments with one to five bedrooms and 40–500 square metres are eligible. Missing or out-of-scope examples are excluded. The training code does not open URLs. Sales are a separate optional comparison, and a model trained on advertised totals does not establish transaction value.

For a rental export, supply both `--rent` and `--rent-holdout` with separate authorized CSVs. Supply property_group_id, observed_on, permission_record_id, city (Amman), neighborhood, property_type (apartment), area_sqm, bedrooms, furnished (yes/no), rent_amount_jod, rent_period (month/year), price_type (asking) and lease_duration_months (at least 12). Use non-identifying group codes and verify permissions independently. Include several dates for chronological training, calibration and test partitions. The trainer rejects a sale CSV as rent input. Rental model support has synthetic tests only.

The trainer fits a regularized robust regression of log asking price per square metre on area, neighborhood, bedroom count and age or furnishing. For a single-day sale snapshot, a stable group split keeps identical predictor combinations together. This cannot rule out all duplicate advertisements. Supported districts require eight training records and observed feature values. The interval uses a pooled absolute log-residual calibration quantile targeting 80%. The app shows measured test coverage because the target is not guaranteed. Report error on supported rows and the number of abstentions together. The trainer refuses a model that fails to improve on a neighborhood median price-per-square-metre baseline. Keep a new untouched later sample for release acceptance. Do not rely on this research prototype for a transaction.

## Prepare rental observations

Use a licensed rental export or observations supplied by consenting owners. [OpenSooq Jordan section 6.1(o)](https://jo.opensooq.com/en/termOfUse?view=termOfUse) requires express permission for automated collection. Confirm that the data agreement covers the intended research and training. The converter reads local CSV files only. It neither obtains permission nor verifies the permission record. Never include contact details, supporting documents or property addresses.

```powershell
py -B backend/scripts/valuation/rental_import.py --template .ajerni-tools/rent-fields.csv
py -B backend/scripts/valuation/rental_import.py --input .ajerni-tools/authorized.csv --limit 10
py -B backend/scripts/valuation/rental_import.py --input .ajerni-tools/authorized.csv .ajerni-tools/later.csv --out .ajerni-tools/rent-ready.csv
py -B -m unittest discover -s backend/scripts/valuation
```

Use a new output path. Without `--out` the importer only prints aggregate checks. A small sample tests ingestion. Use multiple collection dates and omit the limit for training. Each source must supply a stable nonpersonal property group code across reposts and a nonpersonal reference to the actual permission record. Do not derive lease length from the rent frequency.

- Amounts in `rent_amount_jod` are explicit JOD. An export using `price` must include a JOD `currency` column. Arabic and Western digits are supported, including annual rent divided by 12 in the trainer. The importer accepts aliases for observation time, size, period, furnishing and district. It rejects unknown periods, missing permissions, non-apartments, sale categories and stays under 12 months.
- Only required fields leave the importer. Identifiers are hashed, not anonymized, and the output is still private. Manually review district labels and grouping before use. The earliest eligible observation wins across files. Conflicting records on the earliest date exclude the entire group. Supply consistent corrected data before evaluation.
- Direct rental training repeats the same validation and first-observation rule as the importer. Training, calibration and test dates never overlap. Boundaries use the 65% and 82% targets where feasible and move to a valid date to preserve minimum counts. No test errors influence the split.
- The trainer needs at least 150 unique eligible groups across at least three dates, at least 100 training rows, eight training examples per supported neighborhood and at least 20 supported rows in each of calibration and testing. These minima alone cannot guarantee an acceptable model. A later independent holdout is still required.
- Pass `--rent .ajerni-tools/rent-ready.csv --rent-holdout .ajerni-tools/later-ready.csv` alongside the existing sale and benchmark sources when preparing a combined snapshot. Do not import evaluation fixtures into the active database. A single rental feed must never overwrite the other modes by accident.

### Conflicting first observations

For each property the importer takes the earliest eligible date across the supplied exports. It excludes a property when two normalized rows disagree on that earliest day, including conflicting rent, features or permission identifiers. The quality report counts affected properties under `conflicting_groups`. Equivalent decimal spellings of the same price are accepted. A later observation cannot replace an ambiguous first day. Check rejected groups with the data owner before making a corrected export. The CLI and direct rental trainer use the same rule.

Run `py -m unittest discover -s backend/scripts/valuation` on Windows with the pinned NumPy dependency. The tests exercise the importer on synthetic records. They provide no property-level rental accuracy measurement.

## V3 rental evidence and evaluation

Keep the independent later holdout out of all development CSVs and converter calls. Use a separate converter invocation and the same stable group codes for each dataset. The trainer checks for shared property groups and enforces strictly later observation dates. For export the later sample must supply at least 20 supported observations, matching the minimum for internal test data. Both evaluations must beat the training district median per square metre on MAE. The CLI exports only aggregates and coefficients. Keep those artifacts private. Approval of provenance, permissions, independence and model quality requires human review.

The trainer reports supported and abstained counts, MAE, median absolute error, RMSE, median absolute percentage error and measured interval coverage. Neighborhood results require eight supported holdout rows per cell. The API separately validates the snapshot, date ordering, training and evaluation counts, coefficient coverage and benchmark comparison. Existing sale snapshots remain compatible. Missing rental evidence yields no supported areas and an insufficient-data response. Synthetic validation establishes pipeline behavior only.

On 17 December 2026, the [Dawarna index](https://dawarna.com/market/rent-index/) provided area medians. [Nisrean Thalji's JResi-Jordan v1](https://data.mendeley.com/datasets/jc37zs34f5/1) lists a sale CSV and dictionary. Neither supplies the required property-level rental observations. No new market model was trained or activated.

## Local sale reevaluation for #82

The private one-day OpenSooq export contained 1,327 rows. The sale pipeline removed 267 other property types, 70 incomplete or out-of-scope rows and 26 duplicates. It retained 964 observations. The export lacks city and currency columns, so its Amman and JOD scope still depends on provenance. The importer rejects contradictory or empty values when those columns exist. It groups district spelling variants differing only in case or whitespace under the first spelling, blocks obvious addresses and keeps identical feature combinations in one partition. Check district labels manually before use.

The unchanged robust estimator and two fixed comparators used the same training rows and the same 89 supported examples out of 160 test observations. The 71 abstentions were attributed to the first unsupported attribute in order, with 48 district, 20 area, one bedroom count and two condition cases. No holdout tuning or model activation occurred.

| Method | Mean absolute error in JOD |
| --- | ---: |
| District median price per square metre | 26,560.12 |
| Ridge regression with the same predictors and penalty, without robust reweighting | 23,138.91 |
| Robust regression | 23,085.81 |

The robust estimator had median absolute error of 11,637.25 JOD, RMSE of 36,512.42 JOD, mean absolute percentage error of 17.2% and median absolute percentage error of 11.9%. The interval calibrated on 90 supported examples covered 71.9% of supported test cases, below the 80% target. The gap between RMSE and median error suggests large misses. The small difference from ridge on a single date does not establish superiority across time. Collect later observations and verify coverage before relying on these estimates.

Local inference only, Windows, Intel Core i7-13620H, Node 26.13.1, TypeScript via ts-node. With the private snapshot in memory, cycle through all 24 supported districts using each minimum area and first supported bedroom count and condition. After 1,000 warmups, 10,000 sequential calls to `predict` measured with `performance.now()` yielded median 0.0085 ms, P95 0.0159 ms and P99 0.0194 ms. This excludes authentication, database access and HTTP. These data provide no individual rental evaluation.

## Sale model selection on training data only (AI-04, #82)

Run the sale command above with the same locally authorized snapshot. The sale trainer now selects the fit on training data before setting the interval on the calibration split. It uses the original grouped partitions and the same features and inference formula. The monthly rental estimator remains unchanged.

For each training group, its original slot modulo five assigns the validation fold. Every candidate sees the same supported validation rows. Each fold learns its own neighborhood support from the other four folds. The fixed grid combines three shrinkage values (1.5, 0.25, 6), two robust residual cutoffs (0.18, 0.08) and either equal or area-proportional weights. The trainer minimizes pooled validation MAE in JOD and keeps the first fit on ties. With fewer than 50 supported validation rows overall or fewer than five in any fold it keeps the prior defaults. The trainingValidation metrics record the decision. Regression tests perturb calibration and test prices to check that neither can select the coefficients.

The one-day local export contained 1,327 rows and no rental ads. After 267 other property types, 70 invalid or out-of-scope records and 26 duplicates were excluded, 964 sale rows remained. Of these, 646 went to training, 158 to calibration and 160 to testing. Validation supported 65, 62, 64, 57 and 74 observations per fold. The selected fit used 0.25 shrinkage, 0.18 cutoff and equal weights. Pooled validation MAE fell from 20,494.03 to 20,455.26 JOD.

| Metric | Previous fit | Selected fit |
| --- | ---: | ---: |
| Test support | 89/160 | 89/160 |
| Mean absolute error (JOD) | 23,085.81 | 22,764.57 |
| Median absolute error (JOD) | 11,637.25 | 11,922.94 |
| RMSE (JOD) | 36,512.42 | 35,185.05 |
| Mean absolute percentage error | 17.2% | 17.3% |
| Coverage of nominal 80% interval | 71.9% | 75.3% |

The selected fit reduced test MAE by 321.24 JOD (1.39%) while median and percentage errors increased. Both intervals used 90 supported calibration rows. Coverage still falls short of 80%. The district baseline remained at 26,560.12 JOD. These figures reuse a previously reported test set and cannot establish accuracy on later dates. No model was activated. The individual rental requirements above still apply.

## Repeated imports and later evaluation (#82)

The converter now marks both hashed references with aj1_ on export. Treat this prefix as reserved. Reimporting the same prepared rows together with their original input preserves property counts. Mixed legacy hashes and their direct rehashes stop the import. Rebuild older files from the original permitted observations. Verified rent predictions report error, coverage and sample sizes from the strictly later holdout. The model date still describes the fitted snapshot.

For sales, run python backend/scripts/valuation/evaluate_sale.py SNAPSHOT ORIGINAL_CSV LATER_CSV privately. Match the snapshot to the original development export and remove repeated ad IDs before scoring. The command rejects overlapping dates, excludes matching profiles (neighborhood, area, bedrooms, age) and repeated later profiles, and reports aggregate errors without fitting. Profile equivalence is a conservative proxy, not proof of unique properties. Samples with fewer than 20 supported rows are labelled small. Estimates concern asking prices only. Do not tune against the later set.

An initial 23 December check of frozen revision 59ce7b14 on 24 newer Amman examples supported 14 and declined nine by district and one by area. MAE was 28,377.29 JOD and mean absolute percentage error was 13.0%. This convenience sample is too small for a market-wide claim. The monthly ad research sample lacks verified property groups, lease duration and observation dates spanning multiple days. It was excluded from training.

## Private capture validation · 24 December 2026

Use research_rentals.py only with the private, prefiltered Amman apartment monthly asking-price captures. It assumes that source contract and cannot authenticate a provider or establish data rights. Keep all inputs and outputs outside Git. Use the same Python environment as train.py.

    python backend/scripts/valuation/research_rentals.py --input DAY1.csv DAY2.csv --template missing.csv
    python backend/scripts/valuation/research_rentals.py --input DAY1.csv DAY2.csv DAY3.csv --evidence verified.csv --out development.csv
    python backend/scripts/valuation/research_rentals.py --input LATER.csv --evidence verified-later.csv --development development.csv --out later.csv

The private template contains date and ad digest. Supply only verified rows, with the provider's stable pseudonymous apartment group, permission record reference and actual lease duration in months. Never substitute an ad ID or infer duration from monthly billing. Run without --out for counts. Repeated captures use the earliest valid record per group. Check every rejection with the data provider. The export verifies date partitions, supported examples and later independence. Existing trainer and publication checks still apply.

The 23 and 24 December captures have 151 and 155 observations, respectively. All 151 earlier ads recur. The 155 distinct ads yield zero verified groups. No capture was used for training. Collect at least 150 verified apartments over three development dates with enough distinct groups for training, calibration and test, plus another 20 supported, independent apartments on a later date. The frozen sale estimator and neighborhood references remain separate.

## Matched comparison and source audit · 24 December 2026

The frozen sale comparison now derives the district median price per square metre exclusively from training rows. Of 57 later cases, 31 were supported. The model had lower error in 22. MAE was 27,280.65 JOD versus 33,964.21 for the baseline. The paired mean reduction was 6,683.56 JOD. A descriptive 95% percentile interval from 2,000 paired resamples was 1,410.70 to 12,047.12 JOD. It assumes independent cases and cannot correct selection bias or establish citywide accuracy. No coefficients were changed. On the same 31 cases, median absolute error was 18,012.25 JOD, RMSE was 38,666.01 JOD, mean absolute percentage error was 14.0% and the nominal 80% interval covered 74.2%. The percentage error is not an accuracy score.

The [JResi Jordan v1 file list](https://data.mendeley.com/datasets/jc37zs34f5/1) identifies a sale CSV. [Dawarna](https://dawarna.com/market/rent-index/) publishes aggregate references and [Jordan's Department of Statistics](https://dosweb.dos.gov.jo/DataBank/Census2015/HousingUnits/Housing_2.11.pdf) reports rent bands. None supplies the required dated apartment identities and verified lease durations. Keep them out of individual rental training.

## Open sale dataset · 24 December 2026

The sale model can now be trained from a public file, [JResi-Jordan-2025-2026](https://doi.org/10.17632/jc37zs34f5.2) by Nisrean Thalji, CC BY 4.0. Download `residential_for_sale_jordan.csv` in a browser. The converter checks its SHA-256 and copies only the trainer's fields. The app shows the credit under each sale estimate. The licence notes that third-party content may need further permission.

```powershell
py -B backend/scripts/valuation/open_sale_import.py "$openCsv" --out .ajerni-tools/open-sale.csv
py -B backend/scripts/valuation/train.py --sale .ajerni-tools/open-sale.csv --index "$indexJson" --out .ajerni-tools/market.json
node backend/scripts/valuation/import-local.mjs .ajerni-tools/market.json
```

Import this snapshot together with the app version that shows the new credit. The trainer and price formula are unchanged. Of 5,203 rows, 2,697 apartments remained: 1,774 for training, 456 for calibration and 467 for testing. The converter drops prices outside 150 to 3,000 JOD per square metre, a limit set before scoring. It ignores `area_m2`, which disagreed with the advertisement text in 2,556 of 2,992 comparable Amman apartments. `surface_area` matched the text in all 2,556.

| Metric | Previous model | Open dataset |
| --- | ---: | ---: |
| Test advertisements supported | 89/160 | 392/467 |
| Neighborhoods | 24 | 45 |
| Mean absolute error (JOD) | 22,764.57 | 20,558.58 |
| Neighborhood baseline error (JOD) | 26,560.12 | 23,745.74 |
| Reduction | 14.3% | 13.4% |
| Mean absolute percentage error | 17.3% | 16.3% |
| Coverage of the nominal 80% interval | 75.3% | 82.9% |

The columns use different test advertisements, so their errors must not be compared directly. On 300 shared advertisements in a separate experiment, a refit with the same inputs had an MAE of 22,831 JOD against 22,364 for the previous model, a difference within chance. Some of these advertisements may have been in the previous model's development data. The gain is wider support, not lower error.

The paired mean reduction against the baseline was 3,187.15 JOD, with a descriptive 95% interval of 1,558.39 to 4,812.24 from 2,000 resamples. The model had lower error in 229 of 392 cases. It did worse than the baseline in 4 of the 19 neighborhoods with at least eight supported test advertisements: 7th Circle, Shafa Badran, Tabarboor and Um Uthaiena.

Limits:

- The file has no date per advertisement. The displayed date, 26 July 2026, is when the publisher uploaded it. No later sample has been scored with this model.
- The experiment also tried floor, furnishing, bathrooms, amenities and boosted trees. None was clearly better. Its test advertisements overlap this test set, so these figures are not from an untouched sample.
- Prices are asking prices from online advertisements. They do not establish market value or accuracy across Amman.
- This dataset has no rents, so the app gives no rent estimate for an individual home.

## GP1 rental comparison supplement · 24 December 2026

The authenticated POST /api/v1/valuation/estimate can return an optional comparables array alongside an existing neighborhood reference. Both Flutter price screens distinguish the Dawarna benchmark from OpenSooq asking rents. Each supplemental group gives capture date, billing period, ad count and monthly JOD equivalents of the first quartile, median and third quartile. Yearly prices are divided by twelve. They do not establish a minimum contract term. A group matches the area and bedroom count only. Size, furnishing and lease terms can vary.

The private captures contained 920 records across two capture dates and 747 distinct advertisement identifiers. After keeping the most recent row per ad, excluding same-day conflicts and applying the active neighborhood and bedroom list, price and size bounds and a minimum of eight records per date and billing period, 193 ads contributed to 11 groups. No property-level labels or price history were inferred. Ad IDs are not apartment IDs. These descriptive ranges are neither prediction intervals nor individual rent predictions.

Local research setup, from the repository root with an authorized private valuation snapshot and captures outside Git:

    python -B backend/scripts/valuation/comparables.py --snapshot PRIVATE_SNAPSHOT.json --input FIRST.csv SECOND.csv DATED.csv --out .ajerni-local-supabase/comparables.json

Run after preparing the disposable stack. Use the exact header constants SAMPLE and DATED in the importer. The output contains only approved aggregates in integer fils. It uses exclusive creation. Preserve previous outputs privately when refreshing. Start the compiled API through backend/scripts/local.mjs. The file is read at startup only in local development with the loopback Supabase origin. Without it, reference prices still work and the panel stays hidden. To roll back, move the private JSON outside that directory and restart the local API. Never commit the captures, snapshot or research file. A fresh checkout requires locally authorized data to reproduce this optional panel.

Verify with Python unittest discovery under backend/scripts/valuation, node tool/verify.mjs backend ai mobile, and an authenticated check of reference prices. Example on this local snapshot: Khalda, three bedrooms, 20 yearly ads, monthly equivalent median 541.667 JOD and middle half 479.167 to 781.250 JOD. Keep individual rent disabled until verified group identities, usage rights, durations, date splits, support and later performance satisfy the existing criteria.

## Public data only · 25 December 2026

The current model. It replaces the figures in the open sale dataset section above.

- Sale prices are trained from JResi-Jordan alone. Of 2,977 converted rows, `clean_sales.py` kept 2,803 by fixed rules: 49 had too many bedrooms for the size, 110 were repeats, 10 were outside the price or size limits and 5 had no building age. It also gives each area one spelling, shared with the rent index.
- 80% of the ads train the model and its ranges, by cross-checking inside that 80%. The other 20% was held back. Similar homes always stay on the same side.
- The app shows the likely range, about half of comparable ads, and not one exact figure.
- There is no rent estimate for an individual home. An experiment with advertised rents from a classifieds site was removed, because its terms require express permission for automated collection. The app shows the published Dawarna median by neighborhood and bedrooms, with its source.
- The GP1 demonstration shows the optional advertised-rent comparison above beside the Dawarna median, from a private file outside Git. The source site's terms require express permission for automated collection, so confirm that permission before any wider use.

| Metric on held-back advertisements | Result |
| --- | ---: |
| Advertisements priced | 505/600 |
| Neighborhoods | 49 |
| Mean absolute error (JOD) | 21,750.57 |
| Neighborhood baseline error (JOD) | 27,350.70 |
| Reduction | 20.5% |
| Mean absolute percentage error | 15.7% |
| Median absolute percentage error | 12.3% |
| Prices inside the likely range | 47.9% |
| Prices inside the nominal 80% range | 81.8% |

The model had a higher error than the baseline in 3 of the 24 neighborhoods with at least eight priced test advertisements: 4th Circle, Al Jandaweel and Tabarboor. Earlier experiments saw ads from this same dataset, so the held-back ads are not a fully independent sample. The split, the cleaning rules and the added home details changed together, so do not compare these figures directly with the earlier table.

```powershell
python backend/scripts/valuation/open_sale_import.py residential_for_sale_jordan.csv --out .ajerni-tools/open-sale.csv
python backend/scripts/valuation/clean_sales.py --input .ajerni-tools/open-sale.csv --out .ajerni-tools/open-sale-clean.csv
python backend/scripts/valuation/train.py --sale .ajerni-tools/open-sale-clean.csv --index "$indexJson" --out .ajerni-tools/market.json
```

## Similar homes (25 December 2026)

Sale estimates also look up what similar homes were advertised for. `train.py --rows` writes the public
listings to the ignored `.ajerni-local-supabase/sales.json`. Homes are matched on neighborhood, bedrooms,
size, age and the optional details, which are relaxed in a fixed order until five match; with too few,
areas with a similar price per square metre are used. The app shows the lowest and highest matching asking
prices. The headline is half the median of those prices, each moved to the asked size and details by the
model, and half the model. Chosen on training folds, then scored once on the 505 priced holdout ads:
median error 12.3%, mean error 21,833 JOD (model alone 12.3% and 21,751). A plain average of matching ads
was worse (15.9% and 26,560 JOD), so it is not used. Rent has no individual listings here, so the app shows
area figures and, when a bedroom count is missing, the closest one. Test statistics are no longer shown in the app.
