import { randomUUID } from 'node:crypto';
import { applicationDefault, cert, deleteApp, initializeApp, App } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import {
  IdentityUnavailable, IdentityVerifier, InvalidIdentityToken, VerifiedIdentity,
} from '../application/ports/identity-verifier.js';

export interface FirebaseTokenClient {
  verifyIdToken(token: string, checkRevoked: boolean): Promise<{ uid: string }>;
}

const invalidTokenCodes = new Set([
  'auth/invalid-id-token',
  'auth/id-token-expired', 'auth/id-token-revoked', 'auth/user-disabled',
  'auth/user-not-found', 'auth/tenant-id-mismatch',
]);

function classify(error: unknown): Error {
  const code = error !== null && typeof error === 'object' && 'code' in error ? error.code : undefined;
  if (code === 'auth/argument-error' || code === 'auth/invalid-argument') {
    // Admin 14 tambien usa invalid-argument cuando falla la descarga de claves.
    // Solo los mensajes conocidos de validacion se consideran fallo del token.
    const message = error !== null && typeof error === 'object' && 'message' in error ? error.message : '';
    return typeof message === 'string' && /^(Firebase ID token |Decoding Firebase ID token |verifyIdToken\(\) expects )/.test(message)
      ? new InvalidIdentityToken() : new IdentityUnavailable();
  }
  return typeof code === 'string' && invalidTokenCodes.has(code)
    ? new InvalidIdentityToken()
    : new IdentityUnavailable();
}

export class FirebaseIdentityVerifier implements IdentityVerifier {
  private pending = 0;

  constructor(
    private readonly client: FirebaseTokenClient,
    private readonly timeoutMs = 5000,
    private readonly maxPending = 32,
  ) {}

  async verify(token: string): Promise<VerifiedIdentity> {
    if (!token || token.length > 16384) throw new InvalidIdentityToken();
    if (this.pending >= this.maxPending) throw new IdentityUnavailable();
    this.pending++;
    // Admin no expone AbortSignal: conservar el cupo hasta que termine el SDK,
    // aunque venza la espera HTTP, limita el trabajo pendiente en segundo plano.
    const operation = Promise.resolve().then(() => this.client.verifyIdToken(token, true))
      .then(decoded => {
        if (typeof decoded.uid !== 'string' || decoded.uid.length === 0 || decoded.uid.length > 128) {
          throw new InvalidIdentityToken();
        }
        return { uid: decoded.uid };
      })
      .catch(error => { throw error instanceof InvalidIdentityToken ? error : classify(error); })
      .finally(() => { this.pending--; });
    let timer: ReturnType<typeof setTimeout> | undefined;
    try {
      return await Promise.race([
        operation,
        new Promise<never>((_, reject) => {
          timer = setTimeout(() => reject(new IdentityUnavailable()), this.timeoutMs);
        }),
      ]);
    } finally {
      clearTimeout(timer);
    }
  }
}

export class ManagedFirebaseIdentityVerifier implements IdentityVerifier {
  private app?: App;
  private verifier?: FirebaseIdentityVerifier;

  constructor(private readonly projectId: string, private readonly teachingPilot = false,
    private readonly serviceAccount?: { projectId: string; clientEmail: string; privateKey: string }) {}

  async verify(token: string): Promise<VerifiedIdentity> {
    try {
      if (!this.verifier) {
        if (this.teachingPilot && (this.projectId !== 'demo-apugo-teaching' ||
          process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099')) throw new IdentityUnavailable();
        const credential = this.teachingPilot ? {
          getAccessToken: async () => ({ access_token: 'owner', expires_in: 300 }),
        } : this.serviceAccount ? cert(this.serviceAccount) : applicationDefault();
        this.app = initializeApp({ projectId: this.projectId, credential }, `apugo-${randomUUID()}`);
        this.verifier = new FirebaseIdentityVerifier(getAuth(this.app));
      }
      return await this.verifier.verify(token);
    } catch (error) {
      if (error instanceof InvalidIdentityToken || error instanceof IdentityUnavailable) throw error;
      throw new IdentityUnavailable();
    }
  }

  async onApplicationShutdown(): Promise<void> {
    if (this.app) await deleteApp(this.app);
  }
}
