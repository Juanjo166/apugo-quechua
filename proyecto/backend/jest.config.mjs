export default {
  testEnvironment: 'node',
  testMatch: ['<rootDir>/test/jest/*.test.mjs'],
  transform: {},
  coverageProvider: 'v8',
  collectCoverageFrom: [
    'dist/modules/catalog/infrastructure/in-memory-lesson-catalog.js',
    'dist/modules/leaderboard/infrastructure/cached-leaderboard.repository.js',
    'dist/modules/teaching-pilot/application/content.js',
    'dist/modules/teaching-pilot/application/evaluations.js',
    'dist/modules/lesson-completion/domain/lesson-scoring.js',
    'dist/modules/rewards/domain/activity-reward-policy.js',
  ],
  coverageReporters: ['text', 'html', 'lcov', 'json-summary'],
};
