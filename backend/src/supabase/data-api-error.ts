import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';

export function throwDataApiError(error: { code: string } | null): never {
  switch (error?.code) {
    case '22003':
    case '23514':
      throw new BadRequestException('Invalid request');
    case '42501':
      throw new ForbiddenException('Action not permitted');
    case 'P0002':
      throw new NotFoundException('Resource not found');
    case 'P0001':
    case '23P01':
    case '40001':
      throw new ConflictException('Resource or idempotency state changed');
    default:
      throw new ServiceUnavailableException('Data service unavailable');
  }
}
