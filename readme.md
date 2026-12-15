jump_and_learn/
├── .github/workflows/
│   └── flutter_ci.yml                                      # [LOCKED] CI: flutter analyze & flutter test
├── assets/
│   ├── animations/                                         # [NEW] Auth brand animations directory
│   │   └── jump_mascot.riv                                 # [NEW] Rive illustration asset (recolored at runtime to Indigo tokens)
│   ├── audio/                                              # [M5] SFX: charge_1200ms, jump, land, land_perfect, fail, correct
│   ├── images/                                             # [M5] 2.5D tiles, sprites, UI icons
│   └── seed_data/
│       └── seed_data.json                                  # [LOCKED] Demo topics, flashcards & questions seed JSON
├── docs/                                                   # [NEW] Architecture & design documentation
│   └── design_system.md                                    # [NEW] V2 Indigo + Neutral Slate design tokens, components & motion spec
├── web/
│   └── index.html                                          # [MODIFIED] 3-dot jumping CSS splash (light/dark), "J" favicon, 400ms fade-out
├── lib/
│   ├── main.dart                                           # [LOCKED] Firebase init + ProviderScope
│   ├── app.dart                                            # [LOCKED][MODIFIED] Wired AppTheme.light / AppTheme.dark
│   ├── firebase_options.dart                               # [LOCKED] FlutterFire CLI config
│   ├── dev_preview.dart                                    # [GITIGNORED] Local single-screen sandbox
│   ├── core/
│   │   ├── motion.dart                                     # [NEW] Centralized motion durations, curves & reduceMotion helper
│   │   ├── constants/
│   │   │   └── app_enums.dart                              # [LOCKED] UserRole, ContentStatus, GameDifficulty, GameMode
│   │   ├── models/
│   │   │   └── app_models.dart                             # [LOCKED] UserProfile, FlashcardItem, TopicModel, QuestionModel, LeaderboardEntry
│   │   ├── providers/
│   │   │   └── game_session_provider.dart                  # [LOCKED] Cross-screen session state (topic, mode, room, timers, falls, accuracy)
│   │   ├── router/
│   │   │   └── app_router.dart                             # [LOCKED][MODIFIED] Added AuthScaffold ShellRoute, SharedAxisTransition, /forgot & /reset-password
│   │   ├── theme/                                          # [M7] Global Design System (V2)
│   │   │   ├── app_tokens.dart                             # [NEW] Light/Dark ThemeExtension<AppTokens>, context.tokens, radii & neutral shadows (e1-e3)
│   │   │   └── app_theme.dart                              # [NEW] Explicit ColorScheme light/dark ThemeData, Plus Jakarta Sans, button styles & AppSurfaceCard
│   │   ├── utils/                                          # [LOCKED] Shared formatters & helpers
│   │   └── widgets/
│   │       └── role_loading_screen.dart                    # [LOCKED] Loading gate while resolving auth & role
│   ├── features/
│   │   ├── auth/
│   │   │   ├── data/auth_repository.dart                   # [LOCKED] FirebaseAuth + users/{uid}
│   │   │   ├── providers/auth_provider.dart                # [LOCKED] Auth & role streams
│   │   │   └── presentation/
│   │   │       ├── login_screen.dart                       # [M1][MODIFIED] V2 login UI, Caps Lock hint, unified error copy & illustration hooks
│   │   │       ├── register_screen.dart                    # [M1][MODIFIED] V2 signup UI, Programme Autocomplete, 4-bar strength meter & rules
│   │   │       ├── forgot_password_screen.dart             # [M1][NEW] Forgot password UI -> email sent success state (callback placeholder)
│   │   │       ├── reset_password_screen.dart              # [M1][NEW] Reset password UI with strength meter -> updated state (callback placeholder)
│   │   │       ├── profile_screen.dart                     # [M1] feat/m1-auth — Profile info, role badge & sign-out UI
│   │   │       └── widgets/                                # [M1][NEW] Shared Auth V2 shell & UI components
│   │   │           ├── auth_scaffold.dart                  # [NEW] Shared desktop/tablet/mobile shell & fixed left gradient animation panel
│   │   │           ├── auth_widgets.dart                   # [NEW] AuthTextField, AuthSubmitButton, AuthInlineBanner, AuthShakeWrapper, SkeletonShimmer
│   │   │           ├── auth_illustration_controller.dart   # [NEW] Decoupled ValueNotifier controller (idle/typing/passwordHidden/success/error)
│   │   │           ├── jump_mascot_widget.dart             # [NEW] Rive asset stage, runtime Indigo recoloring, 8% pedestal, reduced-motion & IgnorePointer
│   │   │           └── mascot_controller.dart              # [DEL] V1 legacy controller (replaced by auth_illustration_controller.dart)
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
│   │   │       └── quiz_overlay_dialog.dart                # [M4][MODIFIED] Random 3-choice wrong penalty (-1/-2 tiles, 5-10s freeze) & Fall Revive alert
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
│       ├── game_page.dart                                  # [LOCKED][MODIFIED] Wired penalty callbacks, roomCode seed & RTDB ghost sync
│       ├── jump_learn_game.dart                            # [M5][MODIFIED] Added retreating phase, freeze timer resume & opponent ghost management
│       ├── physics/isometric_math.dart                     # [M5] feat/m5-flame-engine — 2.5D projection & parabola math
│       ├── components/
│       │   ├── charge_indicator.dart                       # [M5] feat/m5-flame-engine — Power bar, trajectory preview & bursts
│       │   ├── platform_component.dart                     # [M5] feat/m5-flame-engine — 2.5D platform rendering & hitboxes
│       │   ├── player_component.dart                       # [M5] feat/m5-flame-engine — Squash charge, jump, fall & respawn animations
│       │   ├── ghost_player_component.dart                 # [M6][NEW] Translucent non-colliding opponent ghost sprite with hop & name pill
│       │   └── opponent_ghost.dart                         # [DEL] Unused legacy placeholder (replaced by ghost_player_component.dart)
│       └── overlays/
│           ├── game_hud_overlay.dart                       # [M5] feat/m5-flame-engine — Live stopwatch, progress dots & penalty toast
│           └── respawn_banner.dart                         # [M5] feat/m5-flame-engine — Fall-and-respawn penalty banner
├── test/
│   ├── login_screen_test.dart                              # [M1] feat/m1-auth — Login widget tests
│   └── widget_test.dart                                    # [LOCKED] Root smoke test
├── firestore.rules                                         # [LOCKED] Student/Teacher/Admin Firestore security rules
├── database.rules.json                                     # [LOCKED] RTDB multiplayer room security rules
├── firebase.json                                           # [LOCKED] Firebase CLI deploy config
├── pubspec.yaml                                            # [LOCKED][MODIFIED] Added animations, rive, material_symbols_icons & assets/animations/
├── analysis_options.yaml                                   # [LOCKED] Dart static linter rules
└── README.md                                               # [MODIFIED] Add link to docs/design_system.md