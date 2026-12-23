import { normalizeRentalRoute } from './http/rental-route';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import {
  FastifyAdapter,
  NestFastifyApplication,
} from '@nestjs/platform-fastify';
import { SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module';
import { resolveSimulatedVerificationRuntime } from './contracts/simulated-verification-origin';
import { configureApp, createOpenApi } from './http/configure-app';

import { runtimePolicy } from './http/runtime-policy';

async function bootstrap() {
  const policy = runtimePolicy(process.env);
  const port = Number(process.env.PORT ?? '3000');
  if (!Number.isInteger(port) || port < 1 || port > 65_535) {
    throw new Error('Invalid API port');
  }

  const app = await NestFactory.create<NestFastifyApplication>(
    AppModule,
    new FastifyAdapter({
      rewriteUrl: (request: { url?: string }) => normalizeRentalRoute(request.url ?? '/'),
    }),
    { abortOnError: false },
  );
  try {
    configureApp(app);
    app.enableShutdownHooks();
    if (policy.swagger) {
      SwaggerModule.setup('api/docs', app, createOpenApi(app));
    }
    const { host } = resolveSimulatedVerificationRuntime(process.env);
    await app.listen(port, host);
  } catch (error) {
    await app.close();
    throw error;
  }
}

bootstrap().catch(() => {
  Logger.error('Ajerni API failed to start', 'Bootstrap');
  process.exitCode = 1;
});
