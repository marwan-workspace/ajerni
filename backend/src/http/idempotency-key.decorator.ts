import { createParamDecorator, ExecutionContext } from '@nestjs/common';
import type { FastifyRequest } from 'fastify';

export const idempotencyHeader = {
  name: 'Idempotency-Key',
  required: true,
  description: 'Caller-generated UUID reused only for the same command',
};

export const IdempotencyKey = createParamDecorator(
  (_: unknown, context: ExecutionContext) =>
    context.switchToHttp().getRequest<FastifyRequest>().headers[
      'idempotency-key'
    ],
);
