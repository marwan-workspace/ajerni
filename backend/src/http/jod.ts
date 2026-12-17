// Match the database's integral ranges. The optional fraction is whole fils.
export const rentPattern = /^(?:0|[1-9]\d{0,9})(?:\.\d{1,3})?$/;
export const salePattern = /^(?:0|[1-9]\d{0,11})(?:\.\d{1,3})?$/;
export const positiveRentPattern =
  /^(?!0(?:\.0{1,3})?$)(?:0|[1-9]\d{0,9})(?:\.\d{1,3})?$/;

export function jodFils(amount: string): bigint {
  if (!salePattern.test(amount)) throw new RangeError('Invalid JOD amount');
  const [whole, fraction = ''] = amount.split('.');
  return BigInt(whole + fraction.padEnd(3, '0'));
}

// PostgREST returns numeric columns as JSON numbers. The supported range
// has at most 15 significant digits. Reject extra precision instead of rounding.
export function formatJod(amount: number): string {
  const fils = jodFils(String(amount));
  return `${fils / 1000n}.${String(fils % 1000n).padStart(3, '0')}`;
}
