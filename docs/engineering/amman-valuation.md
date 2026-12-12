# Amman apartment asking prices

Issue [#82](https://github.com/marwan-workspace/ajerni/issues/82) · FR-11 and AI-04 · research in the signed-in account screen. The order of existing rental screens stays intact. Owner and renter roles may use the same non-personal estimates.

## Run locally

From the repository root, load the Desktop SDK paths with `. ./tool/desktop.ps1`. Install the training dependency in an isolated environment if needed. The running API and app do not require Python. See the [demo guide](gp1-demo.md) for Docker, SDKs and the two terminals. Never upload a listing file, snapshot, test credentials or model weights to GitHub. Get permission for each data use before deployment.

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

For rent, add --rent with a separate authorized CSV. Supply property_group_id, observed_on, permission_record_id, city (Amman), neighborhood, property_type (apartment), area_sqm, bedrooms, furnished (yes/no), rent_amount_jod, rent_period (month/year), price_type (asking) and lease_duration_months (at least 12). Use non-identifying group codes and verify permissions independently. Include several dates for chronological training, calibration and test partitions. The trainer rejects a sale CSV as rent input. Rental model support has synthetic tests only.

The trainer fits a regularized robust regression of log asking price per square metre on area, neighborhood, bedroom count and age or furnishing. For a single-day sale snapshot, a stable group split keeps identical predictor combinations together. This cannot rule out all duplicate advertisements. Supported districts require eight training records and observed feature values. The interval uses a pooled absolute log-residual calibration quantile targeting 80%. The app shows measured test coverage because the target is not guaranteed. Report error on supported rows and the number of abstentions together. The trainer refuses a model that fails to improve on a neighborhood median price-per-square-metre baseline. Keep a new untouched later sample for release acceptance. Do not rely on this research prototype for a transaction.
