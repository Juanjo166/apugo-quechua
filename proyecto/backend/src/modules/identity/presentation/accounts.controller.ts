import { BadRequestException, Controller, Get, Header, HttpCode, Inject, Post, Req, UseGuards } from '@nestjs/common';
import { BootstrapAccount, GetCurrentAccount } from '../application/accounts.js';
import { Account } from '../domain/account.js';
import { AuthenticatedRequest, FirebaseAuthGuard } from './firebase-auth.guard.js';

interface AccountRequest extends AuthenticatedRequest {
  body?: unknown;
  query?: Record<string, unknown>;
  headers: AuthenticatedRequest['headers'] & {
    'content-length'?: string;
    'transfer-encoding'?: string;
  };
}

function validateEmptyInput(request: AccountRequest): void {
  if (request.query && Object.keys(request.query).length > 0) throw new BadRequestException();
  const body = request.body;
  if (body !== undefined) {
    if (body === null || typeof body !== 'object' || Array.isArray(body) || Object.keys(body).length > 0) {
      throw new BadRequestException();
    }
  } else if (Number(request.headers['content-length'] ?? 0) > 0 || request.headers['transfer-encoding']) {
    // Un body con tipo no soportado no debe ignorarse y crear una cuenta.
    throw new BadRequestException();
  }
}

function response(account: Account) {
  return { data: {
    id: account.id,
    role: account.role,
    status: account.status,
    createdAt: account.createdAt.toISOString(),
  } };
}

@Controller('api/v1')
@UseGuards(FirebaseAuthGuard)
export class AccountsController {
  constructor(
    @Inject(BootstrapAccount) private readonly bootstrap: BootstrapAccount,
    @Inject(GetCurrentAccount) private readonly current: GetCurrentAccount,
  ) {}

  @Post('auth/bootstrap')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  async provision(@Req() request: AccountRequest) {
    validateEmptyInput(request);
    return response(await this.bootstrap.execute(request.identity!.uid));
  }

  @Get('me')
  @Header('Cache-Control', 'no-store')
  async me(@Req() request: AccountRequest) {
    validateEmptyInput(request);
    return response(await this.current.execute(request.identity!.uid));
  }
}
