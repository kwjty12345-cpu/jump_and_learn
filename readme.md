jump_and_learn/
├── .github/workflows/
│   └── flutter_ci.yml                                      # CI workflow for analyze and test
├── assets/
│   ├── animations/
│   │   └── jump_mascot.riv                                 # Rive illustration for auth screens
│   ├── audio/                                              # Game sound effects
│   ├── images/                                             # 2.5D tiles, sprites, and icons
│   └── seed_data/
│       └── seed_data.json                                  # Initial topics, flashcards, and questions
├── docs/
│   └── design_system.md                                    # Neo-Arcade UI tokens, components, and motion spec
├── web/
│   └── index.html                                          # Web entry, 3-dot jumping splash screen, and favicon
├── lib/
│   ├── main.dart                                           # App entry point and Firebase initialization
│   ├── app.dart                                            # Root MaterialApp.router and theme configuration
│   ├── firebase_options.dart                               # Firebase platform configuration
│   ├── dev_preview.dart                                    # Local single-screen UI preview sandbox
│   ├── core/
│   │   ├── motion.dart                                     # Centralized animation durations, curves, and accessibility helpers
│   │   ├── constants/
│   │   │   └── app_enums.dart                              # Shared enums (roles, content status, difficulty, mode)
│   │   ├── models/
│   │   │   └── app_models.dart                             # Core data models (user, flashcard, topic, question, leaderboard)
│   │   ├── providers/
│   │   │   └── game_session_provider.dart                  # Cross-screen session state (topic, mode, room, timers, stats)
│   │   ├── router/
│   │   │   └── app_router.dart                             # GoRouter configuration and role-based route guards
│   │   ├── theme/
│   │   │   ├── app_tokens.dart                             # Light and dark color, spacing, radius, and shadow tokens
│   │   │   └── app_theme.dart                              # ThemeData, typography scale, and button styles
│   │   ├── utils/                                          # Shared formatters and helper utilities
│   │   └── widgets/
│   │       ├── arcade_widgets.dart                         # Reusable Neo-Arcade UI primitives (cards, buttons, inputs, strips)
│   │       ├── dev_placeholder_screen.dart                 # Development placeholder view
│   │       └── role_loading_screen.dart                    # Loading screen while resolving auth and user role
│   ├── features/
│   │   ├── auth/
│   │   │   ├── data/auth_repository.dart                   # FirebaseAuth and user profile persistence
│   │   │   ├── providers/auth_provider.dart                # Auth state and user profile providers
│   │   │   └── presentation/
│   │   │       ├── login_screen.dart                       # Sign-in screen
│   │   │       ├── register_screen.dart                    # Student registration screen
│   │   │       ├── forgot_password_screen.dart             # Password reset request screen
│   │   │       ├── reset_password_screen.dart              # New password setup screen
│   │   │       ├── profile_screen.dart                     # User profile details and sign-out screen
│   │   │       └── widgets/
│   │   │           ├── auth_scaffold.dart                  # Responsive split-panel layout shell for auth routes
│   │   │           ├── auth_widgets.dart                   # Auth form inputs, submit button, banners, and shake wrapper
│   │   │           ├── auth_illustration_controller.dart   # Reactive state controller for auth illustration
│   │   │           └── jump_mascot_widget.dart             # Rive illustration wrapper with runtime token recoloring
│   │   ├── lobby/
│   │   │   ├── data/lobby_repository.dart                  # Approved topics Firestore stream
│   │   │   ├── providers/lobby_provider.dart               # Lobby topic providers
│   │   │   └── presentation/
│   │   │       ├── lobby_screen.dart                       # Main lobby layout, responsive docks, and countdown flow
│   │   │       ├── subject_selector.dart                   # Subject filter and searchable stage grid
│   │   │       ├── difficulty_sheet.dart                   # Challenge tier selector
│   │   │       └── widgets/
│   │   │           └── lobby_widgets.dart                  # Top bar, loadout panel, room code boxes, and countdown overlay
│   │   ├── warmup/
│   │   │   ├── data/warmup_repository.dart                 # Topic study notes and flashcards loader
│   │   │   ├── providers/warmup_provider.dart              # Warmup topic provider
│   │   │   └── presentation/
│   │   │       ├── countdown_banner.dart                   # Study phase countdown timer
│   │   │       ├── flashcard_deck.dart                     # Interactive flip-card study deck
│   │   │       └── warmup_screen.dart                      # Pre-game study screen
│   │   ├── quiz/
│   │   │   ├── data/
│   │   │   │   ├── firestore_seeder.dart                   # Admin seed data uploader
│   │   │   │   └── quiz_repository.dart                    # Shuffled quiz question loader
│   │   │   ├── providers/quiz_provider.dart                # Quiz questions provider
│   │   │   └── presentation/
│   │   │       └── quiz_overlay_dialog.dart                # Checkpoint quiz and fall-revive modal
│   │   ├── multiplayer/
│   │   │   ├── data/multiplayer_repository.dart            # Realtime Database room and race progress sync
│   │   │   ├── domain/multiplayer_models.dart              # Room and player state models
│   │   │   ├── providers/multiplayer_providers.dart        # Room stream and multiplayer controller
│   │   │   └── presentation/
│   │   │       ├── room_lobby_screen.dart                  # 6-digit room waiting lobby
│   │   │       ├── warmup_sync_overlay.dart                # Post-warmup synchronization overlay
│   │   │       └── race_progress_hud.dart                  # Live multiplayer race progress bar
│   │   ├── leaderboard/
│   │   │   ├── data/leaderboard_repository.dart            # Leaderboard score storage and queries
│   │   │   ├── providers/leaderboard_provider.dart         # Leaderboard repository provider
│   │   │   └── presentation/
│   │   │       ├── result_screen.dart                      # Post-run summary and score submission
│   │   │       └── leaderboard_screen.dart                 # Topic and difficulty rankings screen
│   │   ├── teacher/
│   │   │   ├── data/teacher_material_repository.dart       # Teacher topic, flashcard, and question CRUD
│   │   │   ├── providers/teacher_provider.dart             # Teacher content streams
│   │   │   └── presentation/
│   │   │       ├── teacher_dashboard_screen.dart           # Teacher submissions overview
│   │   │       ├── material_editor_screen.dart             # Study notes and flashcards editor
│   │   │       └── question_editor_screen.dart             # Quiz question editor
│   │   └── admin/
│   │       ├── data/admin_review_repository.dart           # Content approval and user role management
│   │       ├── providers/admin_provider.dart               # Moderation queue and user list providers
│   │       └── presentation/
│   │           ├── admin_dashboard_screen.dart             # Admin moderation queue and seeder controls
│   │           ├── content_review_screen.dart              # Topic content inspection screen
│   │           └── user_management_screen.dart             # User role management screen
│   └── game/
│       ├── game_page.dart                                  # Flame game host, quiz bridge, and RTDB ghost sync
│       ├── jump_learn_game.dart                            # Core FlameGame loop, physics, penalties, and audio
│       ├── physics/isometric_math.dart                     # 2.5D isometric projection and jump arc math
│       ├── components/
│       │   ├── charge_indicator.dart                       # Jump charge gauge and trajectory preview
│       │   ├── platform_component.dart                     # 2.5D platform tile rendering and collision
│       │   ├── player_component.dart                       # Player sprite animations and state transitions
│       │   └── ghost_player_component.dart                 # Translucent multiplayer opponent ghost
│       └── overlays/
│           ├── game_hud_overlay.dart                       # In-game timer, tile progress, and penalty alerts
│           └── respawn_banner.dart                         # Fall and respawn notification banner
├── test/
│   ├── login_screen_test.dart                              # Login widget tests
│   └── widget_test.dart                                    # Root app smoke test
├── firestore.rules                                         # Firestore security rules
├── database.rules.json                                     # Realtime Database security rules
├── firebase.json                                           # Firebase deployment configuration
├── pubspec.yaml                                            # Package dependencies and asset declarations
├── analysis_options.yaml                                   # Dart analyzer lint rules
└── README.md                                               # Project overview and documentation links