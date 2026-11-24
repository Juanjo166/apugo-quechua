// Independiente del driver SQL para conservar la frontera de infraestructura.
export class AccountStorageUnavailable extends Error {
  constructor() { super('Persistencia de cuentas no disponible.'); }
}
