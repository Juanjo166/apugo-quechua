export const IDENTITY_VERIFIER = Symbol('IDENTITY_VERIFIER');

export interface VerifiedIdentity {
  readonly uid: string;
}

export interface IdentityVerifier {
  verify(token: string): Promise<VerifiedIdentity>;
}

export class InvalidIdentityToken extends Error {
  constructor() { super('Token de identidad invalido.'); }
}

export class IdentityUnavailable extends Error {
  constructor() { super('Verificacion de identidad no disponible.'); }
}
