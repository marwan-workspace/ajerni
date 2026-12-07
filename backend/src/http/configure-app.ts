import { ValidationPipe } from '@nestjs/common';
import { NestFastifyApplication } from '@nestjs/platform-fastify';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { ApiErrorFilter, ApiErrorResponse } from './api-error.filter';

export function configureApp(app: NestFastifyApplication) {
  app.setGlobalPrefix('api/v1');
  app.useGlobalFilters(new ApiErrorFilter());
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );
}

export function createOpenApi(app: NestFastifyApplication) {
  const config = new DocumentBuilder()
    .setTitle('Ajerni API')
    .setDescription('Mobile property marketplace for Jordan')
    .setVersion('1.0')
    .addBearerAuth()
    .addGlobalResponse(
      { status: 400, type: ApiErrorResponse },
      { status: 404, type: ApiErrorResponse },
      { status: 500, type: ApiErrorResponse },
      { status: 503, type: ApiErrorResponse },
    )
    .build();
  return SwaggerModule.createDocument(app, config);
}
