// Alias publico del ranking (SDD-009). El cliente envia el nombre visible que ya
// muestra la app; el servidor lo normaliza y nunca expone el UID ni el correo.
export interface RankingProfile {
  readonly rankingId: string;
  readonly displayName: string;
}

export type RankingProfileRejection = 'profile_not_initialized' | 'account_inactive';

export class RankingProfileRejected extends Error {
  constructor(readonly code: RankingProfileRejection) { super(code); }
}

export class InvalidDisplayName extends Error {
  constructor() { super('Nombre visible no valido.'); }
}

export interface RankingProfileRepository {
  save(verifiedUid: string, displayName: string): Promise<RankingProfile | RankingProfileRejection>;
}

export function normalizeDisplayName(input: unknown): string {
  if (typeof input !== 'string') throw new InvalidDisplayName();
  const name = input.normalize('NFC').replace(/\s+/gu, ' ').trim();
  if (name.length < 1 || [...name].length > 40 || /[\u0000-\u001f\u007f-\u009f]/u.test(name)) {
    throw new InvalidDisplayName();
  }
  return name;
}

export class SaveRankingProfile {
  constructor(private readonly repository: RankingProfileRepository) {}

  async execute(verifiedUid: string, input: unknown): Promise<RankingProfile> {
    const displayName = normalizeDisplayName(input);
    const result = await this.repository.save(verifiedUid, displayName);
    if (typeof result === 'string') throw new RankingProfileRejected(result);
    return result;
  }
}
