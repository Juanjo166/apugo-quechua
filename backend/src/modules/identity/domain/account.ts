export type Role = 'student' | 'teacher' | 'admin';
export type AccountStatus = 'active' | 'inactive';

export interface Account {
  readonly id: string;
  readonly role: Role;
  readonly status: AccountStatus;
  readonly createdAt: Date;
}
