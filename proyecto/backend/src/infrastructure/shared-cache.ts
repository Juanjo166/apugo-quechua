import { createClient } from 'redis';

/**
 * Cache compartida entre instancias de la API (Redis en produccion).
 *
 * Es "fail-open": si Redis no responde, las lecturas devuelven `null` y las
 * escrituras se ignoran, de modo que la API sigue funcionando contra
 * PostgreSQL. Nunca es la fuente de verdad.
 */
export interface SharedCache {
  get(key: string): Promise<string | null>;
  set(key: string, value: string, ttlMs: number): Promise<void>;
  hashGet(key: string, field: string): Promise<string | null>;
  hashSet(key: string, field: string, value: string, ttlMs: number): Promise<void>;
  /** Acorta la vida de la clave a `ttlMs` como maximo; nunca la alarga. */
  expireWithin(key: string, ttlMs: number): Promise<void>;
  delete(key: string): Promise<void>;
}

export const SHARED_CACHE = Symbol('SHARED_CACHE');

/** Tiempo maximo de una operacion de cache antes de tratarla como fallo. */
export const CACHE_COMMAND_TIMEOUT_MS = 250;

type Client = ReturnType<typeof createClient>;

export class RedisSharedCache implements SharedCache {
  private readonly client: Client;
  private healthy = true;

  constructor(url: string, private readonly timeoutMs = CACHE_COMMAND_TIMEOUT_MS) {
    this.client = createClient({
      url,
      // Sin cola offline: si Redis cae, los comandos fallan de inmediato.
      disableOfflineQueue: true,
      socket: {
        connectTimeout: 2000,
        reconnectStrategy: retries => Math.min(200 * 2 ** retries, 5000),
      },
    });
    this.client.on('error', () => this.mark(false));
    this.client.on('ready', () => this.mark(true));
  }

  /** Conecta en segundo plano; la API arranca aunque Redis no este listo. */
  start(): void {
    this.client.connect().catch(() => this.mark(false));
  }

  onApplicationShutdown(): Promise<void> {
    return this.stop();
  }

  async stop(): Promise<void> {
    try {
      if (this.client.isOpen) await this.client.close();
    } catch {
      this.client.destroy();
    }
  }

  get(key: string) {
    return this.run(() => this.client.get(key), null);
  }

  async set(key: string, value: string, ttlMs: number) {
    await this.run(() => this.client.set(key, value, { expiration: { type: 'PX', value: ttlMs } }), null);
  }

  hashGet(key: string, field: string) {
    return this.run(async () => (await this.client.hGet(key, field)) ?? null, null);
  }

  async hashSet(key: string, field: string, value: string, ttlMs: number) {
    await this.run(async () => {
      // NX: el TTL lo fija la primera escritura, asi el hash completo vence a
      // tiempo aunque se sigan agregando campos.
      await this.client.multi().hSet(key, field, value).pExpire(key, ttlMs, 'NX').exec();
    }, null);
  }

  async expireWithin(key: string, ttlMs: number) {
    await this.run(() => this.client.pExpire(key, ttlMs, 'LT'), null);
  }

  async delete(key: string) {
    await this.run(() => this.client.del(key), null);
  }

  private async run<T, F>(command: () => Promise<T>, fallback: F): Promise<T | F> {
    if (!this.client.isReady) return fallback;
    let timer: NodeJS.Timeout | undefined;
    try {
      return await Promise.race([
        command(),
        new Promise<never>((_, reject) => { timer = setTimeout(() => reject(new Error('timeout')), this.timeoutMs); }),
      ]);
    } catch {
      this.mark(false);
      return fallback;
    } finally {
      clearTimeout(timer);
    }
  }

  private mark(healthy: boolean) {
    if (healthy === this.healthy) return;
    this.healthy = healthy;
    // Sin detalles de conexion: la URL puede contener la contrasena.
    if (healthy) console.info('Cache Redis disponible.');
    else console.error('Cache Redis no disponible; se usa PostgreSQL.');
  }
}

/** Cache en memoria para pruebas; mismo contrato que Redis. */
export class MemorySharedCache implements SharedCache {
  readonly values = new Map<string, { value: string; expiresAt: number }>();
  readonly hashes = new Map<string, { fields: Map<string, string>; expiresAt: number }>();
  failing = false;

  constructor(private readonly now: () => number = () => Date.now()) {}

  async get(key: string) {
    if (this.failing) return null;
    const entry = this.values.get(key);
    return entry && entry.expiresAt > this.now() ? entry.value : null;
  }

  async set(key: string, value: string, ttlMs: number) {
    if (!this.failing) this.values.set(key, { value, expiresAt: this.now() + ttlMs });
  }

  async hashGet(key: string, field: string) {
    if (this.failing) return null;
    const entry = this.hashes.get(key);
    return entry && entry.expiresAt > this.now() ? entry.fields.get(field) ?? null : null;
  }

  async hashSet(key: string, field: string, value: string, ttlMs: number) {
    if (this.failing) return;
    let entry = this.hashes.get(key);
    if (!entry || entry.expiresAt <= this.now()) {
      entry = { fields: new Map(), expiresAt: this.now() + ttlMs };
      this.hashes.set(key, entry);
    }
    entry.fields.set(field, value);
  }

  async expireWithin(key: string, ttlMs: number) {
    if (this.failing) return;
    const expiresAt = this.now() + ttlMs;
    for (const entry of [this.values.get(key), this.hashes.get(key)]) {
      if (entry) entry.expiresAt = Math.min(entry.expiresAt, expiresAt);
    }
  }

  async delete(key: string) {
    if (this.failing) return;
    this.values.delete(key);
    this.hashes.delete(key);
  }
}
