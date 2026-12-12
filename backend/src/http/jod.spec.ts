import { formatJod } from './jod';

describe('scale-two database values to JOD response strings', () => {
  it.each([
    [0, '0.000'],
    [0.01, '0.010'],
    [350, '350.000'],
    [350.1, '350.100'],
    [350.25, '350.250'],
    [999999999999.99, '999999999999.990'],
  ])('renders %s as %s', (amount, expected) => {
    expect(formatJod(amount)).toBe(expected);
  });
});
