// Internal pipe for audit_sale.py. The test rows omit their asking prices.
import { readFileSync } from 'node:fs';
import { predict } from '../../dist/valuation/property-valuation.js';

const { model, training, queries, evidence } = JSON.parse(readFileSync(0, 'utf8'));
const snapshot = { revision: 'offline-audit', models: { sale: model } };
const answers = queries.map(([neighborhood, areaSqm, bedrooms, condition, extras]) => {
  const input = { ...extras, neighborhood, areaSqm, bedrooms, condition, mode: 'sale' };
  const result = predict(snapshot, input, training);
  return evidence ? result : [result.jod, result.similarScope];
});
process.stdout.write(JSON.stringify(answers));
