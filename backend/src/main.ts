import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import {
  FastifyAdapter,
  NestFastifyApplication,
} from '@nestjs/platform-fastify';
import { SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module';
import { configureApp, createOpenApi } from './http/configure-app';

async function bootstrap() {
  const port = Number(process.env.PORT ?? '3000');
  if (!Number.isInteger(port) || port < 1 || port > 65_535) {
    throw new Error('Invalid API port');
  }

  const app = await NestFactory.create<NestFastifyApplication>(
    AppModule,
    new FastifyAdapter(),
    { abortOnError: false },
  );
  try {
    configureApp(app);
    app.enableShutdownHooks();
    if (process.env.NODE_ENV !== 'production') {
      SwaggerModule.setup('api/docs', app, createOpenApi(app));
    }
    const host =
      process.env.NODE_ENV === 'development' &&
      process.env.AJERNI_LOCAL_SUPABASE === 'true'
        ? '127.0.0.1'
        : '0.0.0.0';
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
