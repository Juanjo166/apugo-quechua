import type { PoolConfig } from 'pg';

// Bases gestionadas (Supabase) exigen TLS con su propia CA. Con el certificado
// se verifica la cadena completa; sin el, se conserva el comportamiento local.
// La URL no debe llevar sslmode: pg lo antepondria a esta configuracion.
export function postgresSsl(ca: string | undefined): Pick<PoolConfig, 'ssl'> {
  return ca ? { ssl: { ca, rejectUnauthorized: true } } : {};
}
