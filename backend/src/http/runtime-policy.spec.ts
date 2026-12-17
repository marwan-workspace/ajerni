import { runtimePolicy } from './runtime-policy';

const production = {
  NODE_ENV: 'production',
  SUPABASE_ANON_KEY: 'sb_publishable_synthetic00000000000000',
  SUPABASE_SERVICE_ROLE_KEY: ['sb', 'secret', 'synthetic'.repeat(3)].join('_'),
};

describe('runtime policy', () => {
  it('exposes interactive docs only in explicit development', () => {
    expect(runtimePolicy({ NODE_ENV: 'development' }).swagger).toBe(true);
    expect(runtimePolicy(production).swagger).toBe(false);
    expect(
      runtimePolicy({ ...production, AJERNI_LOCAL_SUPABASE: 'false' }).swagger,
    ).toBe(false);
    expect(runtimePolicy({ ...production, NODE_ENV: 'staging' }).swagger).toBe(
      false,
    );
    expect(() => runtimePolicy({ NODE_ENV: 'prod' })).toThrow();
    expect(() => runtimePolicy({})).toThrow();
  });

  it.each([
    { Ajerni_Local_Demo_Signing: 'true' },
    { AJERNI_DEMO_VERIFICATION_BASE_URL: 'https://test.invalid' },
    { AJERNI_LOCAL_SUPABASE: 'true' },
    { AJERNI_LOCAL_DEMO_SIGNING: 'true' },
    { AJERNI_LOCAL_DEMO_IDENTITY: 'true' },
    { AJERNI_LOCAL_DEMO_OWNERSHIP: 'true' },
    { AJERNI_LOCAL_DEMO_NETWORK: 'true' },
    { AJERNI_LOCAL_JWT_SECRET: 'fixture' },
    { SUPABASE_ANON_KEY: 'sb_secret_fixture' },
    { SUPABASE_SERVICE_ROLE_KEY: 'sb_publishable_synthetic00000000000000' },
    { SUPABASE_SERVICE_ROLE_KEY: '   ' },
    { SUPABASE_SERVICE_ROLE_KEY: 'your-supabase-service-role-key' },
  ])('rejects unsafe hosted settings %#', (overrides) => {
    expect(() => runtimePolicy({ ...production, ...overrides })).toThrow();
  });
});

it('recognizes legacy roles and rejects their reversal', () => {
  const key = (role: string) =>
    'fixture.' +
    Buffer.from(JSON.stringify({ role })).toString('base64url') +
    '.test';
  const legacy = {
    ...production,
    SUPABASE_ANON_KEY: key('anon'),
    SUPABASE_SERVICE_ROLE_KEY: key('service_role'),
  };
  expect(runtimePolicy(legacy).swagger).toBe(false);
  expect(() =>
    runtimePolicy({ ...legacy, SUPABASE_ANON_KEY: key('service_role') }),
  ).toThrow();
  expect(() =>
    runtimePolicy({ ...legacy, SUPABASE_SERVICE_ROLE_KEY: 'a.b.c' }),
  ).toThrow();
});
