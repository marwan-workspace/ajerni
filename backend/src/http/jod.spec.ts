import { formatJod } from './jod';

describe('exact database amounts to JOD response strings', () => {
  it('rejects a fractional fils instead of rounding it', () => {
    expect(() => formatJod(350.2501)).toThrow(RangeError);
  });

  it.each([
    [0, '0.000'],
    [0.01, '0.010'],
    [350, '350.000'],
    [350.1, '350.100'],
    [350.25, '350.250'],
    [0.001, '0.001'],
    [350.255, '350.255'],
    [999999999999.999, '999999999999.999'],
    [999999999999.99, '999999999999.990'],
  ])('renders %s as %s', (amount, expected) => {
    expect(formatJod(amount)).toBe(expected);
  });
});
