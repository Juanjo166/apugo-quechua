import { CanActivate, ExecutionContext, Inject, Injectable, ServiceUnavailableException, UnauthorizedException } from '@nestjs/common';
import {
  IDENTITY_VERIFIER, IdentityVerifier, InvalidIdentityToken, VerifiedIdentity,
} from '../application/ports/identity-verifier.js';

export interface AuthenticatedRequest {
  headers: { authorization?: string };
  rawHeaders: string[];
  identity?: VerifiedIdentity;
}

@Injectable()
export class FirebaseAuthGuard implements CanActivate {
  constructor(@Inject(IDENTITY_VERIFIER) private readonly verifier: IdentityVerifier) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    delete request.identity;
    const header = request.headers.authorization;
    if (!header) throw new UnauthorizedException({ code: 'missing_token' });
    const duplicates = request.rawHeaders.filter((_, index) => index % 2 === 0)
      .filter(name => name.toLowerCase() === 'authorization').length;
    const match = /^Bearer ([^\s,]+)$/i.exec(header);
    if (duplicates !== 1 || !match || match[1].length > 16384) {
      throw new UnauthorizedException({ code: 'invalid_token' });
    }
    try {
      request.identity = await this.verifier.verify(match[1]);
      return true;
    } catch (error) {
      if (error instanceof InvalidIdentityToken) {
        throw new UnauthorizedException({ code: 'invalid_token' });
      }
      throw new ServiceUnavailableException({ code: 'identity_unavailable' });
    }
  }
}
