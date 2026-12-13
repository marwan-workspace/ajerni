const minimumSamples = 6;
const maximumRentFils = 10_000_000;

function checkComparable(row) {
  const validDate =
    typeof row.observedOn === 'string' &&
    /^\d{4}-\d{2}-\d{2}$/.test(row.observedOn) &&
    Number.isFinite(Date.parse(row.observedOn)) &&
    new Date(row.observedOn).toISOString().slice(0, 10) === row.observedOn;
  if (
    row.synthetic !== true ||
    typeof row.id !== 'string' ||
    !row.id ||
    typeof row.segment !== 'string' ||
    !row.segment ||
    !validDate ||
    !Number.isFinite(row.areaSqM) ||
    row.areaSqM < 10 ||
    row.areaSqM > 2000 ||
    !Number.isSafeInteger(row.askingRentFils) ||
    row.askingRentFils < 1 ||
    row.askingRentFils > maximumRentFils
  ) {
    throw new TypeError('Expected a dated synthetic asking-rent comparable');
  }
}

function mean(values) {
  return values.reduce((sum, value) => sum + value, 0) / values.length;
}

function median(values) {
  const sorted = [...values].sort((left, right) => left - right);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2
    ? sorted[middle]
    : (sorted[middle - 1] + sorted[middle]) / 2;
}

export function estimateSyntheticRent(training, { segment, areaSqM }) {
  if (
    typeof segment !== 'string' ||
    !segment ||
    !Number.isFinite(areaSqM) ||
    areaSqM < 10 ||
    areaSqM > 2000
  ) {
    throw new TypeError('Expected a supported rental segment and a valid area');
  }
  training.forEach(checkComparable);
  if (new Set(training.map(({ id }) => id)).size !== training.length) {
    throw new TypeError('Training comparables contain a duplicate ID');
  }

  const comparable = training.filter((row) => row.segment === segment);
  if (comparable.length < minimumSamples)
    return { status: 'insufficient_data' };
  const areas = comparable.map((row) => row.areaSqM);
  if (areaSqM < Math.min(...areas) || areaSqM > Math.max(...areas)) {
    return { status: 'insufficient_data' };
  }

  const prices = comparable.map((row) => row.askingRentFils);
  const areaMean = mean(areas);
  const priceMean = mean(prices);
  const areaVariance = comparable.reduce(
    (sum, row) => sum + (row.areaSqM - areaMean) ** 2,
    0,
  );
  if (areaVariance === 0) return { status: 'insufficient_data' };
  const slope =
    comparable.reduce(
      (sum, row) =>
        sum + (row.areaSqM - areaMean) * (row.askingRentFils - priceMean),
      0,
    ) / areaVariance;
  const fitted = (area) => priceMean + slope * (area - areaMean);
  const estimate = Math.round(fitted(areaSqM));
  if (estimate < 1 || estimate > maximumRentFils)
    return { status: 'insufficient_data' };
  const spread = Math.ceil(
    Math.max(
      ...comparable.map((row) =>
        Math.abs(row.askingRentFils - fitted(row.areaSqM)),
      ),
    ),
  );

  return {
    status: 'estimated',
    basis: 'synthetic_fixture',
    sampleSize: comparable.length,
    baselineFils: Math.round(median(prices)),
    estimateFils: estimate,
    illustrativeRangeFils: [Math.max(1, estimate - spread), estimate + spread],
  };
}

export function evaluateSyntheticRent(training, holdout) {
  if (!training.length || !holdout.length)
    throw new TypeError('Both data splits are required');
  [...training, ...holdout].forEach(checkComparable);
  const all = [...training, ...holdout];
  const lastTrainingDate = training
    .map(({ observedOn }) => observedOn)
    .sort()
    .at(-1);
  if (
    new Set(all.map(({ id }) => id)).size !== all.length ||
    holdout.some(({ observedOn }) => observedOn <= lastTrainingDate)
  ) {
    throw new TypeError(
      'Evaluation requires unique comparables and a strictly later holdout',
    );
  }

  const matches = holdout.flatMap((row) => {
    const prediction = estimateSyntheticRent(training, row);
    if (prediction.status === 'insufficient_data') return [];
    return [
      {
        baselineError: Math.abs(prediction.baselineFils - row.askingRentFils),
        modelError: Math.abs(prediction.estimateFils - row.askingRentFils),
      },
    ];
  });
  return {
    holdoutCount: holdout.length,
    evaluatedCount: matches.length,
    baselineMaeFils: matches.length
      ? Math.round(mean(matches.map(({ baselineError }) => baselineError)))
      : null,
    modelMaeFils: matches.length
      ? Math.round(mean(matches.map(({ modelError }) => modelError)))
      : null,
  };
}
