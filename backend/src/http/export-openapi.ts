import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { NestFactory } from '@nestjs/core';
import {
  FastifyAdapter,
  NestFastifyApplication,
} from '@nestjs/platform-fastify';
import { AppModule } from '../app.module';
import { configureApp, createOpenApi } from './configure-app';

async function exportOpenApi() {
  const app = await NestFactory.create<NestFastifyApplication>(
    AppModule,
    new FastifyAdapter(),
    { abortOnError: false, logger: false },
  );
  try {
    // Swagger scans route metadata before app.init(), so no JWKS or database call is needed.
    configureApp(app);
    const directory = resolve(process.cwd(), '../docs/api');
    const path = resolve(directory, 'openapi.json');
    const generated = JSON.stringify(createOpenApi(app), null, 2) + '\n';
    if (process.argv.includes('--check')) {
      const saved = await readFile(path, 'utf8');
      if (saved.replace(/\r\n/g, '\n') !== generated) {
        process.stderr.write(
          'OpenAPI is out of date. Run npm run openapi:export in backend.\n',
        );
        process.exitCode = 1;
      }
      return;
    }

    await mkdir(directory, { recursive: true });
    await writeFile(path, generated);
  } finally {
    await app.close();
  }
}

exportOpenApi().catch(() => {
  process.stderr.write('Could not export OpenAPI\n');
  process.exitCode = 1;
});
