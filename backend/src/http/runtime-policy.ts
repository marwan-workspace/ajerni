function matchesRole(value: string, role: 'anon' | 'service_role') {
  if (value.trim() !== value || !value) return false;
  const prefix = role === 'anon' ? 'sb_publishable_' : 'sb_secret_';
  if (value.startsWith(prefix))
    return /^[\w-]{20,}$/.test(value.slice(prefix.length));

  // Catch swapped legacy configuration. Only Supabase authenticates these keys.
  const parts = value.split('.');
  if (parts.length !== 3 || parts.some((part) => !part)) return false;
  try {
    const payload: unknown = JSON.parse(
      Buffer.from(parts[1], 'base64url').toString(),
    );
    return (
      !!payload &&
      typeof payload === 'object' &&
      'role' in payload &&
      payload.role === role
    );
  } catch {
    return false;
  }
}

export function runtimePolicy(env: NodeJS.ProcessEnv) {
  const mode = env.NODE_ENV;
  if (mode === 'development' || mode === 'test') {
    return { swagger: mode === 'development' };
  }
  if (mode !== 'production' && mode !== 'staging') {
    throw new Error('Set an explicit NODE_ENV');
  }
  if (
    Object.entries(env).some(
      ([key, value]) =>
        key.toUpperCase().startsWith('AJERNI_LOCAL_') &&
        value &&
        value !== 'false',
    ) ||
    env.AJERNI_DEMO_VERIFICATION_BASE_URL
  ) {
    throw new Error('Local simulation configuration is forbidden on hosted servers');
  }
  if (
    !matchesRole(env.SUPABASE_ANON_KEY ?? '', 'anon') ||
    !matchesRole(env.SUPABASE_SERVICE_ROLE_KEY ?? '', 'service_role')
  ) {
    throw new Error(
      'Configure separate public and privileged Supabase credentials',
    );
  }
  return { swagger: false };
}
