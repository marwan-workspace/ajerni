import { NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { requireLocalSimulation } from './local-simulated';
import { LOCAL_SUPABASE_ORIGIN } from './supabase-origin';

const local = {
  NODE_ENV: 'development',
  SUPABASE_URL: LOCAL_SUPABASE_ORIGIN,
  AJERNI_LOCAL_SUPABASE: 'true',
  AJERNI_LOCAL_DEMO_IDENTITY: 'true',
  AJERNI_LOCAL_DEMO_OWNERSHIP: 'true',
  AJERNI_LOCAL_DEMO_SIGNING: 'true',
};

describe('local simulation boundary', () => {
  it.each(['identity', 'ownership', 'signing', 'handbook'] as const)(
    'allows %s only on the explicitly configured development stack',
    (feature) => {
      expect(() =>
        requireLocalSimulation(new ConfigService(local), feature),
      ).not.toThrow();
      for (const change of [
        { NODE_ENV: 'production' },
        { AJERNI_LOCAL_SUPABASE: 'false' },
        { SUPABASE_URL: 'https://hosted.example.test' },
      ]) {
        const config = new ConfigService({ ...local, ...change });
        expect(() => requireLocalSimulation(config, feature)).toThrow(
          NotFoundException,
        );
      }
    },
  );

  it.each(['identity', 'ownership', 'signing'] as const)(
    'other simulation switches cannot enable %s',
    (feature) => {
      const config = new ConfigService({
        ...local,
        ['AJERNI_LOCAL_DEMO_' + feature.toUpperCase()]: 'false',
      });
      expect(() => requireLocalSimulation(config, feature)).toThrow(
        NotFoundException,
      );
      expect(() => requireLocalSimulation(config, 'handbook')).not.toThrow();
    },
  );
});
