import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
} from '@nestjs/common';
import { ApiProperty } from '@nestjs/swagger';
import type { FastifyReply, FastifyRequest } from 'fastify';

const knownErrors: Partial<Record<number, readonly [string, string]>> = {
  400: ['INVALID_REQUEST', 'The request contains invalid data'],
  401: ['AUTHENTICATION_REQUIRED', 'Sign in with a valid session'],
  403: ['FORBIDDEN', 'This action is not permitted'],
  404: ['NOT_FOUND', 'The requested resource was not found'],
  409: ['CONFLICT', 'The request conflicts with the current state'],
  413: ['PAYLOAD_TOO_LARGE', 'The request body is too large'],
  415: ['UNSUPPORTED_MEDIA_TYPE', 'The request body format is unsupported'],
  429: ['RATE_LIMITED', 'Too many requests'],
  503: ['SERVICE_UNAVAILABLE', 'The service is temporarily unavailable'],
};

class ApiErrorDetails {
  @ApiProperty({ example: 'INVALID_REQUEST' })
  code!: string;

  @ApiProperty()
  message!: string;

  @ApiProperty()
  requestId!: string;
}

export class ApiErrorResponse {
  @ApiProperty({ type: ApiErrorDetails })
  error!: ApiErrorDetails;
}

@Catch()
export class ApiErrorFilter implements ExceptionFilter {
  catch(exception: unknown, host: ArgumentsHost) {
    const http = host.switchToHttp();
    const request = http.getRequest<FastifyRequest>();
    const reply = http.getResponse<FastifyReply>();
    const status =
      exception instanceof HttpException ? exception.getStatus() : 500;
    const [code, message] =
      knownErrors[status] ??
      (status < 500
        ? ['REQUEST_REJECTED', 'The request was rejected']
        : ['INTERNAL_ERROR', 'The request could not be completed']);
    if (status === 401) {
      reply.header('WWW-Authenticate', 'Bearer');
    }
    if (status >= 500) {
      request.log.error(
        { requestId: request.id, status, code },
        'Request failed',
      );
    }
    void reply
      .code(status)
      .send({ error: { code, message, requestId: request.id } });
  }
}
