jump_and_learn/
├── .github/workflows/
│   └── flutter_ci.yml                                      # [LOCKED] CI: flutter analyze & flutter test
├── assets/
│   ├── audio/                                              # [M5] SFX: charge_1200ms, jump, land, land_perfect, fail, correct
│   ├── images/                                             # [M5] 2.5D tiles, sprites, UI icons
│   └── seed_data/
│       └── seed_data.json                                  # [LOCKED] Demo topics, flashcards & questions seed JSON
├── lib/
│   ├── main.dart                                           # [LOCKED] Firebase init + ProviderScope
│   ├── app.dart                                            # [LOCKED] MaterialApp.router & global theme wiring
│   ├── firebase_options.dart                               # [LOCKED] FlutterFire CLI config
│   ├── dev_preview.dart                                    # [GITIGNORED] Local single-screen sandbox
│   ├── core/
│   │   ├── constants/
│   │   │   └── app_enums.dart                              # [LOCKED] UserRole, ContentStatus, GameDifficulty, GameMode
│   │   ├── models/
│   │   │   └── app_models.dart                             # [LOCKED] UserProfile, FlashcardItem, TopicModel, QuestionModel, LeaderboardEntry
│   │   ├── providers/
│   │   │   └── game_session_provider.dart                  # [LOCKED] Cross-screen session state (topic, mode, room, timers, falls, accuracy)
│   │   ├── router/
│   │   │   └── app_router.dart                             # [LOCKED] GoRouter + Student/Teacher/Admin RBAC guards
│   │   ├── theme/                                          # [M7] Global ThemeData & typography (PR reviewed by Lead)
│   │   ├── utils/                                          # [LOCKED] Shared formatters & helpers
│   │   └── widgets/
│   │       └── role_loading_screen.dart                    # [LOCKED] Loading gate while resolving auth & role
│   ├── features/
│   │   ├── auth/
│   │   │   ├── data/auth_repository.dart                   # [LOCKED] FirebaseAuth + users/{uid}
│   │   │   ├── providers/auth_provider.dart                # [LOCKED] Auth & role streams
│   │   │   └── presentation/
│   │   │       ├── login_screen.dart                       # [M1] feat/m1-auth — Shared Student/Teacher/Admin login UI
│   │   │       ├── register_screen.dart                    # [M1] feat/m1-auth — Student signup UI (keeps role: student)
│   │   │       └── profile_screen.dart                     # [M1] feat/m1-auth — Profile info, role badge & sign-out UI
│   │   ├── lobby/
│   │   │   ├── data/lobby_repository.dart                  # [LOCKED] Streams Firestore approved topics only
│   │   │   ├── providers/lobby_provider.dart               # [LOCKED] approvedTopicsProvider
│   │   │   └── presentation/
│   │   │       ├── lobby_screen.dart                       # [M2] feat/m2-lobby — Student home dashboard UI
│   │   │       ├── subject_selector.dart                   # [M2] feat/m2-lobby — Dynamic discipline & approved topic picker
│   │   │       └── difficulty_sheet.dart                   # [M2] feat/m2-lobby — Difficulty selector UI
│   │   ├── warmup/
│   │   │   ├── data/warmup_repository.dart                 # [LOCKED] Fetches TopicModel (notes + flashcards) from Firestore
│   │   │   ├── providers/warmup_provider.dart              # [LOCKED] warmupTopicProvider
│   │   │   └── presentation/
│   │   │       ├── countdown_banner.dart                   # [M3] feat/m3-warmup — 3-minute countdown UI
│   │   │       ├── flashcard_deck.dart                     # [M3] feat/m3-warmup — Interactive flip-card deck UI
│   │   │       └── warmup_screen.dart                      # [M3] feat/m3-warmup — Notes, flashcards & sync overlay host
│   │   ├── quiz/
│   │   │   ├── data/
│   │   │   │   ├── firestore_seeder.dart                   # [LOCKED] Admin-only seed data uploader
│   │   │   │   └── quiz_repository.dart                    # [LOCKED] Shuffled Firestore question loader
│   │   │   ├── providers/quiz_provider.dart                # [LOCKED] randomizedQuestionsProvider
│   │   │   └── presentation/
│   │   │       └── quiz_overlay_dialog.dart                # [M4] feat/m4-quiz — Checkpoint & fall-revive quiz modal UI
│   │   ├── multiplayer/
│   │   │   ├── data/multiplayer_repository.dart            # [LOCKED] RTDB room & race progress sync
│   │   │   ├── domain/multiplayer_models.dart              # [LOCKED] RTDB room & player models
│   │   │   ├── providers/multiplayer_providers.dart        # [LOCKED] Room/opponent streams & controller
│   │   │   └── presentation/
│   │   │       ├── room_lobby_screen.dart                  # [M6] feat/m6-multiplayer — 6-digit room & ready countdown UI
│   │   │       ├── warmup_sync_overlay.dart                # [M6] feat/m6-multiplayer — Synced waiting overlay after warmup
│   │   │       └── race_progress_hud.dart                  # [M6] feat/m6-multiplayer — Live player vs. opponent HUD
│   │   ├── leaderboard/
│   │   │   ├── data/leaderboard_repository.dart            # [LOCKED] Saves & queries LeaderboardEntry (asc totalTimeMs)
│   │   │   ├── providers/leaderboard_provider.dart         # [LOCKED] leaderboardRepositoryProvider
│   │   │   └── presentation/
│   │   │       ├── result_screen.dart                      # [M7] feat/m7-leaderboard — Post-match summary & save UI
│   │   │       └── leaderboard_screen.dart                 # [M7] feat/m7-leaderboard — Filtered fastest-time leaderboard UI
│   │   ├── teacher/
│   │   │   ├── data/teacher_material_repository.dart       # [LOCKED] CRUD topics/flashcards/questions (forces status: pending)
│   │   │   ├── providers/teacher_provider.dart             # [LOCKED] Teacher submissions & questions streams
│   │   │   └── presentation/
│   │   │       ├── teacher_dashboard_screen.dart           # [M2] feat/m2-lobby — Teacher submissions list & review status UI
│   │   │       ├── material_editor_screen.dart             # [M3] feat/m3-warmup — Topic notes & flashcards authoring UI
│   │   │       └── question_editor_screen.dart             # [M4] feat/m4-quiz — Quiz questions authoring UI
│   │   └── admin/
│   │       ├── data/admin_review_repository.dart           # [LOCKED] Approve/reject topics & update user roles
│   │       ├── providers/admin_provider.dart               # [LOCKED] Moderation queue & user list streams
│   │       └── presentation/
│   │           ├── admin_dashboard_screen.dart             # [M7] feat/m7-leaderboard — Pending review queue & Admin seeder UI
│   │           ├── content_review_screen.dart              # [M7] feat/m7-leaderboard — Inspect topic/flashcards/questions UI
│   │           └── user_management_screen.dart             # [M1] feat/m1-auth — Promote/demote user roles UI
│   └── game/
│       ├── game_page.dart                                  # [LOCKED] Sole bridge wiring Flame, Quiz, RTDB & Session
│       ├── jump_learn_game.dart                            # [M5] feat/m5-flame-engine — FlameGame loop, physics, audio & callbacks
│       ├── physics/isometric_math.dart                     # [M5] feat/m5-flame-engine — 2.5D projection & parabola math
│       ├── components/
│       │   ├── charge_indicator.dart                       # [M5] feat/m5-flame-engine — Power bar, trajectory preview & bursts
│       │   ├── platform_component.dart                     # [M5] feat/m5-flame-engine — 2.5D platform rendering & hitboxes
│       │   ├── player_component.dart                       # [M5] feat/m5-flame-engine — Squash charge, jump, fall & respawn animations
│       │   └── opponent_ghost.dart                         # [M6] feat/m6-multiplayer — Translucent opponent sprite
│       └── overlays/
│           ├── game_hud_overlay.dart                       # [M5] feat/m5-flame-engine — Live stopwatch, progress dots & penalty toast
│           └── respawn_banner.dart                         # [M5] feat/m5-flame-engine — Fall-and-respawn penalty banner
├── test/
│   ├── login_screen_test.dart                              # [M1] feat/m1-auth — Login widget tests
│   └── widget_test.dart                                    # [LOCKED] Root smoke test
├── firestore.rules                                         # [LOCKED] Student/Teacher/Admin Firestore security rules
├── database.rules.json                                     # [LOCKED] RTDB multiplayer room security rules
├── firebase.json                                           # [LOCKED] Firebase CLI deploy config
├── pubspec.yaml                                            # [LOCKED] Dependencies & asset declarations
└── analysis_options.yaml                                   # [LOCKED] Dart static linter rules
```[cite: 4]

---

## Global Rules (DO NOT TOUCH on Any Feature Branch)

All `[LOCKED]` files are integrated and verified against Firebase security rules. Modifying them on feature branches will cause merge conflicts or `PERMISSION_DENIED` errors:

* **Entry, Config & Rules:** `lib/main.dart`, `lib/app.dart`, `lib/firebase_options.dart`, `pubspec.yaml`, `firebase.json`, `firestore.rules`, `database.rules.json`, `analysis_options.yaml`
* **Core Contracts & Router:** `lib/core/constants/app_enums.dart`, `lib/core/models/app_models.dart`, `lib/core/providers/game_session_provider.dart`, `lib/core/router/app_router.dart`, `lib/core/widgets/role_loading_screen.dart`
* **Game Integration Bridge:** `lib/game/game_page.dart`
* **All Data & Provider Layers:** Every `data/`, `domain/`, and `providers/` folder across all features (`auth`, `lobby`, `warmup`, `quiz`, `multiplayer`, `leaderboard`, `teacher`, `admin`). Only edit the `presentation/` UI files assigned to your branch.

---

## Individual Task Assignments (M1 – M7)

### M1 — Branch: `feat/m1-auth`
* **Editable Files:**
  * `lib/features/auth/presentation/login_screen.dart`
  * `lib/features/auth/presentation/register_screen.dart`
  * `lib/features/auth/presentation/profile_screen.dart`
  * `lib/features/admin/presentation/user_management_screen.dart` *(New Admin Role Page)*
  * `test/login_screen_test.dart`
* **Strictly Do Not Touch:**
  * Do not touch `auth_repository.dart`, `auth_provider.dart`, `admin_review_repository.dart`, or `admin_provider.dart`.
  * Do **not** add `context.go('/lobby')` after login (routing is handled automatically by `app_router.dart` based on user role).
  * Do **not** remove `'role': 'student'` when creating a user in `register_screen.dart`.
  * Keep the role dropdown disabled for `isSelf` in `user_management_screen.dart` so an Admin cannot demote themselves.
* **UI & Feature Enhancements:**
  * Add password visibility toggle icons, inline validation feedback, and polished card styling on Login/Register screens.
  * Add profile editing (`displayName` and `major`) in `profile_screen.dart` using `.update()` without touching `role`.
  * In `user_management_screen.dart`, add a search bar (by email/name), role filter chips (`All / Student / Teacher / Admin`), and a confirmation dialog before changing a user's role.
  * Update `test/login_screen_test.dart` to match the updated login subtitle text.

### M2 — Branch: `feat/m2-lobby`
* **Editable Files:**
  * `lib/features/lobby/presentation/lobby_screen.dart`
  * `lib/features/lobby/presentation/subject_selector.dart`
  * `lib/features/lobby/presentation/difficulty_sheet.dart`
  * `lib/features/teacher/presentation/teacher_dashboard_screen.dart` *(New Teacher Role Page)*
* **Strictly Do Not Touch:**
  * Do not touch `lobby_repository.dart`, `lobby_provider.dart`, `teacher_material_repository.dart`, or `teacher_provider.dart`.
  * Do **not** revert to hardcoded `LobbyCatalog` mock data; keep reading live `approvedTopicsProvider`.
  * Do **not** alter `LobbyScreen` constructor callbacks (`onStartGame`, `onLeaderboardTap`) or lowercase `difficulty` values.
* **UI & Feature Enhancements:**
  * Add a topic search bar, flashcard count badges, difficulty tags, and cleaner empty-state visuals on `LobbyScreen`.
  * In `teacher_dashboard_screen.dart`, add status filter chips (`All / Pending / Approved / Rejected`), discipline filtering, and cleaner visual cards highlighting Admin rejection notes.

### M3 — Branch: `feat/m3-warmup`
* **Editable Files:**
  * `lib/features/warmup/presentation/warmup_screen.dart`
  * `lib/features/warmup/presentation/flashcard_deck.dart`
  * `lib/features/warmup/presentation/countdown_banner.dart`
  * `lib/features/teacher/presentation/material_editor_screen.dart` *(New Teacher Role Page)*
* **Strictly Do Not Touch:**
  * Do not touch `warmup_repository.dart`, `warmup_provider.dart`, `teacher_material_repository.dart`, or `teacher_provider.dart`.
  * Do **not** recreate `warmup_mock_data.dart`.
  * Do **not** alter `WarmupScreen` constructor parameters (`topicId`, `roomCode`, `onComplete`, `onQuit`) or remove the `WarmupSyncOverlay` inside its outer `Stack`.
  * In `material_editor_screen.dart`, always submit through `teacherMaterialRepositoryProvider.saveTopic()` so status resets to `pending`.
* **UI & Feature Enhancements:**
  * Add 3D flip animation, swipe gestures, and a progress bar to `FlashcardDeck`; add a red warning highlight during the final 30 seconds in `CountdownBanner`.
  * Improve readability/formatting of `summaryMarkdown` notes.
  * In `material_editor_screen.dart`, add card reordering, a live student-view preview of flashcards, and an unsaved-changes confirmation dialog on back press.

### M4 — Branch: `feat/m4-quiz`
* **Editable Files:**
  * `lib/features/quiz/presentation/quiz_overlay_dialog.dart`
  * `lib/features/teacher/presentation/question_editor_screen.dart` *(New Teacher Role Page)*
* **Strictly Do Not Touch:**
  * Do not touch `quiz_repository.dart`, `firestore_seeder.dart`, `quiz_provider.dart`, `teacher_material_repository.dart`, or `teacher_provider.dart`.
  * Do **not** move `quiz_overlay_dialog.dart` out of `presentation/` or change its constructor parameters (`questions`, `isPenaltyReanswer`, `onQuizCompleted`, `onReviveFailed`, `onAnswerSubmitted`).
  * In `question_editor_screen.dart`, always use `teacherMaterialRepositoryProvider.saveQuestion()` / `deleteQuestion()` (atomic batch update required by `firestore.rules`).
* **UI & Feature Enhancements:**
  * Polish `QuizOverlayDialog` with button feedback animations, clearer visual distinction between Checkpoint Quiz and Fall Revive Challenge, and cleaner layout for long questions/explanations.
  * In `question_editor_screen.dart`, add difficulty filter chips, a "Save & Add Another" button for faster authoring, and clearer visual preview of the correct answer.

### M5 — Branch: `feat/m5-flame-engine`
* **Editable Files:**
  * `lib/game/jump_learn_game.dart`
  * `lib/game/physics/isometric_math.dart`
  * `lib/game/components/charge_indicator.dart`
  * `lib/game/components/platform_component.dart`
  * `lib/game/components/player_component.dart`
  * `lib/game/overlays/game_hud_overlay.dart`
  * `lib/game/overlays/respawn_banner.dart`
  * `assets/audio/*` and `assets/images/*`
* **Strictly Do Not Touch:**
  * **Never** modify `lib/game/game_page.dart` or `lib/game/components/opponent_ghost.dart`.
  * **Never** import Firebase or Riverpod inside Flame engine files.
  * Do **not** change `JumpLearnGame` constructor signature, overlay IDs (`hudOverlayId`, `quizOverlayId`, `respawnOverlayId`), callbacks (`onTriggerQuiz`, `onProgressChanged`, `onCourseCompleted`), or `resumeAfterCorrectAnswer()`.
* **UI & Feature Enhancements:**
  * Polish 2.5D platform styling, landing/perfect-streak particle effects, and player jump animations.
  * Refine `GameHudOverlay` and `RespawnBanner` responsiveness across mobile narrow screens and wide web viewports.
  * Verify full gameplay loop using newly Teacher-created & Admin-approved topics.

### M6 — Branch: `feat/m6-multiplayer`
* **Editable Files:**
  * `lib/features/multiplayer/presentation/room_lobby_screen.dart`
  * `lib/features/multiplayer/presentation/warmup_sync_overlay.dart`
  * `lib/features/multiplayer/presentation/race_progress_hud.dart`
  * `lib/game/components/opponent_ghost.dart`
* **Strictly Do Not Touch:**
  * Do not touch `database.rules.json`, `game_page.dart`, `multiplayer_repository.dart`, `multiplayer_models.dart`, or `multiplayer_providers.dart`.
  * Do **not** alter RTDB paths (`rooms/$roomCode`, `players/$uid`) or field names (`hostUid`, `status`, `warmupStartedAt`, `gameplayStartedAt`).
* **UI & Feature Enhancements:**
  * Polish the 6-digit room code banner, copy feedback, and ready countdown animation in `room_lobby_screen.dart`.
  * Add a live lead/trail indicator (e.g., `+2 platforms ahead`) and clearer disconnect styling in `race_progress_hud.dart`.
  * Enhance visual polish of `opponent_ghost.dart` and verify full 2-player sync end-to-end.

### M7 — Branch: `feat/m7-leaderboard`
* **Editable Files:**
  * `lib/features/leaderboard/presentation/result_screen.dart`
  * `lib/features/leaderboard/presentation/leaderboard_screen.dart`
  * `lib/features/admin/presentation/admin_dashboard_screen.dart` *(New Admin Role Page)*
  * `lib/features/admin/presentation/content_review_screen.dart` *(New Admin Role Page)*
  * `lib/core/theme/` *(Shared theme polish; confirm with Lead before PR)*
* **Strictly Do Not Touch:**
  * Do not recreate `game_result_model.dart`; keep using `LeaderboardEntry` from `app_models.dart`.
  * Do not touch `leaderboard_repository.dart`, `leaderboard_provider.dart`, `admin_review_repository.dart`, or `admin_provider.dart`.
  * Do **not** alter `ResultScreen` constructor arguments or remove `falls` / `accuracy` fields saved in `_saveResult()`.
  * Keep the Admin **Import Demo Seed Data** button strictly inside `admin_dashboard_screen.dart`.
* **UI & Feature Enhancements:**
  * Display `accuracy` (%) and `falls` count cards on `result_screen.dart` (data is already tracked in `gameSessionProvider`).
  * Add a Top-3 podium header and highlight the currently logged-in player's row on `leaderboard_screen.dart`.
  * In `admin_dashboard_screen.dart` and `content_review_screen.dart`, add a search bar, discipline filter, collapsible sections for Notes / Flashcards / Questions, and confirmation feedback for Approve/Reject actions.[cite: 4]

---

## Mandatory Git Sync Workflow (Before Starting Any Edits)

Every teammate must pull the latest integrated `dev` branch into their feature branch **before** editing any file so existing RBAC and Firestore wiring is not overwritten:

```bash
git fetch origin
git checkout feat/mX-xxx
git merge origin/dev
flutter pub get
flutter analyze