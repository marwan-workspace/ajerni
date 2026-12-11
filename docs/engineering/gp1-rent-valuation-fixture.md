# AI Property Valuation fixture checkpoint

Run `node --test backend/scripts/gp1-ai/rent-valuation-fixture.test.mjs` from the repository root. The local fixture validates data shape, compares a median asking-rent baseline with a fitted area model, measures mean absolute error in JOD fils on a later holdout, and reports how many holdout rows received an estimate. It abstains on sparse segments and areas beyond the training data.

The records are synthetic. The error and illustrative range describe this fixture only. They do not measure real rental prices or model accuracy in Jordan. The application does not display the fixture model. Before integrating estimates, obtain authorized dated asking-rent comparables, define a geographic and property-type segment, check duplicates and coverage, validate the held-out data, and agree on how to communicate uncertainty and insufficient data.
