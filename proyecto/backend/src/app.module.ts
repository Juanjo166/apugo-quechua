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
import { GetLessonCatalog, LESSON_CATALOG_REPOSITORY, LessonCatalogRepository } from './modules/catalog/application/lesson-catalog.js';
import { InMemoryLessonCatalog } from './modules/catalog/infrastructure/in-memory-lesson-catalog.js';
import { PostgresLessonCatalogRepository } from './modules/catalog/infrastructure/postgres-lesson-catalog.repository.js';
import { LessonCatalogController } from './modules/catalog/presentation/lesson-catalog.controller.js';
import { GetLessonProgress, LESSON_PROGRESS_REPOSITORY, LessonProgressRepository } from './modules/progress/application/get-lesson-progress.js';
import { PostgresLessonProgressRepository } from './modules/progress/infrastructure/postgres-lesson-progress.repository.js';
import { LessonProgressController } from './modules/progress/presentation/lesson-progress.controller.js';
import { LessonAttempts } from './modules/lesson-completion/application/lesson-attempts.js';
import { PostgresLessonCompletionStore } from './modules/lesson-completion/infrastructure/postgres-lesson-completion.store.js';
import { syntheticLessonCatalog } from './modules/lesson-completion/infrastructure/synthetic-lesson-exercises.js';
import { courseLessonResults } from './modules/lesson-completion/infrastructure/course-lesson-results.js';
import { ReportedResultGrader } from './modules/lesson-completion/application/lesson-attempts.js';
import { LessonAttemptsController } from './modules/lesson-completion/presentation/lesson-attempts.controller.js';
import { ActivityRewards } from './modules/rewards/application/activity-rewards.js';
import { ActivityRewardsController } from './modules/rewards/presentation/activity-rewards.controller.js';
import { PostgresActivityStore } from './modules/rewards/infrastructure/postgres-activity.store.js';
import { syntheticRewardCatalog } from './modules/rewards/infrastructure/synthetic-reward-activities.js';
import { GetLeaderboard } from './modules/leaderboard/application/leaderboard.js';
import { PostgresLeaderboardRepository } from './modules/leaderboard/infrastructure/postgres-leaderboard.repository.js';
import { LeaderboardController } from './modules/leaderboard/presentation/leaderboard.controller.js';
import { SaveRankingProfile } from './modules/leaderboard/application/ranking-profile.js';
import { PostgresRankingProfileRepository } from './modules/leaderboard/infrastructure/postgres-ranking-profile.repository.js';
import { TeachingAdministrationController, TeachingPilotContractController } from './modules/teaching-pilot/presentation/administration.controller.js';
import { PostgresAdministration } from './modules/teaching-pilot/infrastructure/postgres-administration.js';
import { PostgresContent } from './modules/teaching-pilot/infrastructure/postgres-content.js';
import { TeachingContentController } from './modules/teaching-pilot/presentation/content.controller.js';
import { PostgresEvaluations } from './modules/teaching-pilot/infrastructure/postgres-evaluations.js';
import { TeachingEvaluationsController } from './modules/teaching-pilot/presentation/evaluations.controller.js';

export interface AppOverrides {
  verifier?: IdentityVerifier;
  accounts?: AccountRepository;
  catalog?: LessonCatalogRepository;
  catalogCacheClock?: () => number;
  progress?: LessonProgressRepository;
  lessonTrialClock?: () => Date;
}

@Module({})
export class AppModule {
  static register(config: AppConfig, database?: Pick<DatabaseService, 'isReady'>, overrides: AppOverrides = {}): DynamicModule {
    return {
      module: AppModule,
      controllers: [HealthController, AccountsController, OpenApiController, LessonCatalogController, LessonProgressController,
        ...(config.lessonCompletionTrial ? [LessonAttemptsController, ActivityRewardsController, LeaderboardController] : []),
        ...(config.lessonCompletionReported ? [LessonAttemptsController, LeaderboardController] : []),
        ...(config.teachingPilot ? [TeachingAdministrationController, TeachingPilotContractController,
          TeachingContentController, TeachingEvaluationsController] : [])],
      providers: [
        { provide: APP_CONFIG, useValue: config },
        database ? { provide: DatabaseService, useValue: database } : DatabaseService,
        {
          provide: IDENTITY_VERIFIER,
          useFactory: () => overrides.verifier ?? new ManagedFirebaseIdentityVerifier(config.firebaseProjectId, config.teachingPilotSynthetic,
            config.firebaseServiceAccount),
        },
        FirebaseAuthGuard,
        ...(config.teachingPilot ? [{
          provide: PostgresAdministration,
          useFactory: (sql: DatabaseService) => new PostgresAdministration(sql),
          inject: [DatabaseService],
        }, {
          provide: PostgresContent,
          useFactory: (sql: DatabaseService) => new PostgresContent(sql),
          inject: [DatabaseService],
        }, {
          provide: PostgresEvaluations,
          useFactory: (sql: DatabaseService) => new PostgresEvaluations(sql),
          inject: [DatabaseService],
        }] : []),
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
        {
          provide: LESSON_CATALOG_REPOSITORY,
          useFactory: (sql: DatabaseService) => overrides.catalog ?? new PostgresLessonCatalogRepository(sql),
          inject: [DatabaseService],
        },
        {
          provide: GetLessonCatalog,
          useFactory: (catalog: LessonCatalogRepository) => new GetLessonCatalog(catalog),
          inject: [LESSON_CATALOG_REPOSITORY],
        },
        {
          provide: InMemoryLessonCatalog,
          useFactory: (catalog: GetLessonCatalog) => new InMemoryLessonCatalog(catalog, overrides.catalogCacheClock),
          inject: [GetLessonCatalog],
        },
        {
          provide: LESSON_PROGRESS_REPOSITORY,
          useFactory: (sql: DatabaseService) => overrides.progress ?? new PostgresLessonProgressRepository(sql),
          inject: [DatabaseService],
        },
        {
          provide: GetLessonProgress,
          useFactory: (account: GetCurrentAccount, progress: LessonProgressRepository) => new GetLessonProgress(account, progress),
          inject: [GetCurrentAccount, LESSON_PROGRESS_REPOSITORY],
        },
        ...(config.lessonCompletionTrial ? [{
          provide: LessonAttempts,
          useFactory: (sql: DatabaseService) => new LessonAttempts(new PostgresLessonCompletionStore(sql),
            syntheticLessonCatalog, overrides.lessonTrialClock),
          inject: [DatabaseService],
        }, {
          provide: ActivityRewards,
          useFactory: (sql: DatabaseService) => new ActivityRewards(new PostgresActivityStore(sql), syntheticRewardCatalog,
            overrides.lessonTrialClock),
          inject: [DatabaseService],
        }, {
          provide: GetLeaderboard,
          useFactory: (account: GetCurrentAccount, sql: DatabaseService) => new GetLeaderboard(account,
            new PostgresLeaderboardRepository(sql), overrides.lessonTrialClock),
          inject: [GetCurrentAccount, DatabaseService],
        }] : []),
        ...(config.lessonCompletionReported ? [{
          provide: LessonAttempts,
          useFactory: (sql: DatabaseService) => new LessonAttempts(new PostgresLessonCompletionStore(sql, { enroll: true }),
            new ReportedResultGrader(courseLessonResults), overrides.lessonTrialClock),
          inject: [DatabaseService],
        }, {
          provide: GetLeaderboard,
          useFactory: (account: GetCurrentAccount, sql: DatabaseService) => new GetLeaderboard(account,
            new PostgresLeaderboardRepository(sql), overrides.lessonTrialClock),
          inject: [GetCurrentAccount, DatabaseService],
        }, {
          provide: SaveRankingProfile,
          useFactory: (sql: DatabaseService) => new SaveRankingProfile(new PostgresRankingProfileRepository(sql)),
          inject: [DatabaseService],
        }] : []),
      ],
    };
  }
}
