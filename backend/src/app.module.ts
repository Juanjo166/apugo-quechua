import { DynamicModule, Module } from '@nestjs/common';
import { APP_CONFIG, AppConfig } from './infrastructure/config.js';
import { DatabaseService } from './infrastructure/database.service.js';
import { HealthController } from './modules/health/health.controller.js';
import { ACCOUNT_REPOSITORY, AccountRepository } from './modules/identity/application/ports/account.repository.js';
import { BootstrapAccount, GetCurrentAccount } from './modules/identity/application/accounts.js';
import { PostgresAccountRepository } from './modules/identity/infrastructure/postgres-account.repository.js';
import { IDENTITY_VERIFIER, IdentityVerifier } from './modules/identity/application/ports/identity-verifier.js';
import { ManagedFirebaseIdentityVerifier } from './modules/identity/infrastructure/firebase-identity-verifier.js';
import { FirebaseAuthGuard } from './modules/identity/presentation/firebase-auth.guard.js';
import { AccountsController } from './modules/identity/presentation/accounts.controller.js';
import { OpenApiController } from './modules/openapi.controller.js';

export interface AppOverrides {
  verifier?: IdentityVerifier;
  accounts?: AccountRepository;
}

@Module({})
export class AppModule {
  static register(config: AppConfig, database?: Pick<DatabaseService, 'isReady'>, overrides: AppOverrides = {}): DynamicModule {
    return {
      module: AppModule,
      controllers: [HealthController, AccountsController, OpenApiController],
      providers: [
        { provide: APP_CONFIG, useValue: config },
        database ? { provide: DatabaseService, useValue: database } : DatabaseService,
        {
          provide: IDENTITY_VERIFIER,
          useFactory: () => overrides.verifier ?? new ManagedFirebaseIdentityVerifier(config.firebaseProjectId),
        },
        FirebaseAuthGuard,
        {
          provide: ACCOUNT_REPOSITORY,
          useFactory: (sql: DatabaseService) => overrides.accounts ?? new PostgresAccountRepository(sql),
          inject: [DatabaseService],
        },
        {
          provide: BootstrapAccount,
          useFactory: (accounts: AccountRepository) => new BootstrapAccount(accounts),
          inject: [ACCOUNT_REPOSITORY],
        },
        {
          provide: GetCurrentAccount,
          useFactory: (accounts: AccountRepository) => new GetCurrentAccount(accounts),
          inject: [ACCOUNT_REPOSITORY],
        },
      ],
    };
  }
}
