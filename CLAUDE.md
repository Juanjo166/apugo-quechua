# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

> **`OPENSPEC.md` is the project's source of truth** — vision, feature contracts,
> invariants, constraints, planned work, and the development guide. Read it
> before making changes. This file is the operational quick reference: commands
> and the architectural orientation you need to start moving. Where the two
> overlap, OPENSPEC.md is authoritative and should be updated first.

## Project

**ApuGO** — a Flutter app for learning Quechua, modeled on Duolingo. The pubspec name is still `duolingo_clone`, but the app class is `ApuGoApp` and user-facing strings are Spanish. Backend is Firebase (Auth + Firestore, project `apugo-a6a3e`). Targets mobile, desktop, and web; web is deployed to Vercel.

**Write UI strings, comments, and doc comments in Spanish** to match the existing code.

## Commands

```bash
flutter pub get                       # install deps
flutter run                           # run on the connected device
flutter run -d chrome                 # run web
flutter test                          # all tests
flutter test test/lesson_data_test.dart              # one file
flutter test --plain-name "getSentenceWords usa options"   # one test by name
flutter analyze                       # lint (flutter_lints via analysis_options.yaml)
flutter build web --release           # what Vercel builds (vercel.json)
flutter pub run flutter_launcher_icons  # regenerate app icons from assets/images/logo.png
```

Tests are pure-Dart/widget tests only — nothing here mocks Firebase, so anything touching `FirestoreService` is untestable as written.

## Architecture

Layering is by directory under `lib/`: `core/` (theme, responsive), `data/` (static content), `models/`, `services/` (singletons), `screens/`, `widgets/`. There is no state-management package — state is `setState` plus Firestore `StreamBuilder`s, and the singletons are reached directly by constructor call (`FirestoreService()`, `AudioService()`, `PronunciationService()` all return the same instance).

### Startup and auth

`main.dart` → `AuthWrapper` → `LoginScreen` (signed out) or `_AuthenticatedHome` → `FirestoreService.createUserProfile` → `HomeScreen`. `HomeScreen` is a 4-tab `PageView` (Aprender / Practicar / Ranking / Perfil); it renders a bottom nav on mobile and swaps to `WebLayout` (sidebar + optional right stats panel) at ≥768px via `ResponsiveUtils.showSidebar`.

The one global is `themeService` in `main.dart` — a `ChangeNotifier` persisting `ThemeMode` to SharedPreferences, wrapped in a `ListenableBuilder` around `MaterialApp`.

### Course content lives in code, not Firestore

`lib/data/lesson_data.dart` is a ~2000-line `switch (lessonNumber)` returning question maps; `LessonData.lessons` holds the 30 lesson metadata entries (4 units: 1–12, 13–20, 21–28, 29–30). Questions are untyped `Map<String, dynamic>` with a `type` of `multiple`, `match`, `sentence`, or `fill`. `getQuestions` runs `_shuffleOptions` before returning, so option order is not stable across calls. For `sentence` questions always read words via `LessonData.getSentenceWords` — some entries carry `words`, others only `options`.

Dialogues (`dialogue_data.dart`) and phonetic pronunciation entries (`pronunciation_data.dart`) follow the same static-map pattern.

### Reserved lesson numbers

Practice modes reuse the lesson-number channel with sentinel IDs: **98** = mistakes practice, **99** = review, **100** = timed. `getQuestions` returns 15 random questions drawn from all lessons for any number ≥ 99. This is why:

- `LessonData.isCourseLessonNumber` gates real lessons, and `UserProgress.completedLessonsCount` filters through it so practice sessions never inflate lesson counts or crowns.
- `FirestoreService.completeLession` **throws** on a non-course lesson number. Practice screens must call `completePracticeSession` (XP + streak only) plus `incrementPracticeCompleted` instead.

Adding a lesson means adding to both `LessonData.lessons` and the `getQuestions` switch — a metadata entry with no case falls through to the "Error" placeholder question.

### Firestore data model

Everything for a user is one document: `users/{uid}`. Serialization lives in `UserProgress.fromFirestore` / `toFirestore`, with per-lesson state as a nested map keyed by lesson number stringified (`lessonsProgress.<n>`), plus `missedQuestions.<lessonNumber>_<question.hashCode>` and `unlockedAchievements.<id>`. Writes use dotted field paths so unrelated keys aren't clobbered.

Notable server-side rules encoded in `FirestoreService`:
- **XP**: `totalXp` increments; `weeklyXp` is reset lazily by comparing the stored `weeklyXpWeek` against `_currentWeekKey` (Monday-start `YYYY-MM-DD`). Always go through `_buildXpUpdate` so both stay consistent.
- **Streak**: `checkAndUpdateStreak` on activity (same day keeps, +1 day increments, gap resets to 1); `_checkIfStreakBroken` runs at login.
- **Hearts**: max 5, one regenerates per 30 min since `lastHeartLostAt`, computed on read in `checkAndRegenerateHearts`.
- **Leaderboard**: fetches the whole `users` collection and sorts client-side — deliberate, to avoid needing a composite index.
- **Achievements**: `checkAndUnlockAchievements` re-evaluates every rule in `AchievementsList.all` against current progress and awards bonus XP for newly unlocked ones.

Lesson scoring is in `lesson_screen.dart`: 20 points per correct answer, 10 if it's a retry; wrong answers lose a heart, get saved to `missedQuestions`, and re-queue the question at the end of the list. The score is passed straight through as XP.

### Theming

Use `AppColors` and the `ThemeColors` extension on `BuildContext` (`context.textPrimary`, `context.cardColor`, `context.scaffoldBg`, …) rather than hardcoding colors or reading `Theme.of(context)` fields directly — both light and dark must work, and dark-mode contrast regressions are a recurring bug here (see git history). The `// Legacy` block at the bottom of `AppColors` is light-mode-only; don't use it in new code.

### Audio

`AudioService` plays effect sounds from **remote Mixkit URLs** (no bundled audio; `assets/audio/` is declared in pubspec but empty), so sounds silently no-op offline. `PronunciationService` uses `flutter_tts` with a Spanish voice (preferring `es-PE`) and speaks the phonetic respelling from `PronunciationData.getPhonetic`, not the raw Quechua. Both are initialized in `main()` inside a try/catch because web can fail to provide them.

## Web deployment

`vercel.json` clones the Flutter SDK at build time and sets COOP/COEP headers plus a SPA rewrite. `web/index.html` and the icons under `web/icons` are generated-then-customized — the favicon is the app logo.
