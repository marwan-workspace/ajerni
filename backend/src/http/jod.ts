// Listing, offer, contract and charge columns store two fractional digits.
// The public JOD representation always contains three.
export function formatJod(amount: number): string {
  return amount.toFixed(2) + '0';
}
