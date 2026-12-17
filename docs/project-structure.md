# `campus_mobile` — Clean Project Map (Active Files & UI Guide)

> **Filtered live view** — shows **only your active code, assets, tests, and recent changes** (OS boilerplate & empty `.gitkeep` scaffolds are hidden automatically until you add code inside them).  
> Auto-updates via live watcher (`--watch`), Git `pre-commit` hook, and GitHub Actions [`sync-docs.yml`](../.github/workflows/sync-docs.yml).

## 🕒 Created & Edited Recently

| Status | File | What It Is For |
| :--- | :--- | :--- |
| `✏️ Edited` | [`campus_mobile_clean_export.txt`](../campus_mobile_clean_export.txt) | Project file |
| `✏️ Edited` | [`lib/features/academics/data/services/academics_service.dart`](../lib/features/academics/data/services/academics_service.dart) | ✅ Riverpod provider that supplies the shared `AcademicsService` wired with |
| `✏️ Edited` | [`lib/features/chat/presentation/widgets/adaptive_video_call_sheet.dart`](../lib/features/chat/presentation/widgets/adaptive_video_call_sheet.dart) | 🎨 Default microphone DSP settings shared across all adaptive call quality profiles. |
| `✏️ Edited` | [`lib/features/freelance/data/services/freelance_service.dart`](../lib/features/freelance/data/services/freelance_service.dart) | ✅ Riverpod provider exposing the shared `FreelanceService` instance backed |
| `✏️ Edited` | [`lib/core/network/auth_interceptor.dart`](../lib/core/network/auth_interceptor.dart) | ✅ Auto Bearer token attach, cookies & 401 refresh |
| `✏️ Edited` | [`lib/features/freelance/presentation/screens/campus_freelance_screen.dart`](../lib/features/freelance/presentation/screens/campus_freelance_screen.dart) | 🎨 Top-level Northstar freelance workspace screen supporting Freelancer, |
| `✏️ Edited` | [`lib/core/constants/api_endpoints.dart`](../lib/core/constants/api_endpoints.dart) | ✅ Backend base URL & auth/university API routes |
| `✏️ Edited` | [`lib/core/constants/app_colors.dart`](../lib/core/constants/app_colors.dart) | 🎨 Global UI colors (primary, aurora pastels, text, borders) |
| `✏️ Edited` | [`lib/core/network/api_client.dart`](../lib/core/network/api_client.dart) | ✅ Configured Dio client provider |
| `✏️ Edited` | [`lib/core/services/activity_tracker.dart`](../lib/core/services/activity_tracker.dart) | ✅ Immutable record of a user-submitted question and its inferred category. |
| `✏️ Edited` | [`lib/core/storage/secure_storage_service.dart`](../lib/core/storage/secure_storage_service.dart) | ✅ Secure JWT token persistence (Keystore / Credential Vault) |
| `✏️ Edited` | [`lib/core/theme/app_theme.dart`](../lib/core/theme/app_theme.dart) | ✅ Selectable accent glow presets used by the dark obsidian toggle and UI accents. |

---

## 📂 Active Project Structure (with Side Descriptions)

```text
campus_mobile/                                         # Flutter multi-platform app (Android APK, Windows EXE, Web)
├── pubspec.yaml                                       # Dependencies, SDK version & bundled asset paths
├── analysis_options.yaml                              # Dart static analyzer & lint rules
├── README.md                                          # Architecture diagram & setup guide
├── lib/                                               # Your main Dart & Flutter app code
│   ├── core/                                          # Shared app-wide foundations
│   │   ├── constants/                                 # API URLs & global UI color palette
│   │   │   ├── api_endpoints.dart                     # ✅ Backend base URL & auth/university API routes [Edited]
│   │   │   └── app_colors.dart                        # 🎨 Global UI colors (primary, aurora pastels, text, borders) [Edited]
│   │   ├── network/                                   # HTTP client & auth token interceptor
│   │   │   ├── api_client.dart                        # ✅ Configured Dio client provider [Edited]
│   │   │   └── auth_interceptor.dart                  # ✅ Auto Bearer token attach, cookies & 401 refresh [Edited]
│   │   ├── services/                                  # API & platform services
│   │   │   └── activity_tracker.dart                  # ✅ Immutable record of a user-submitted question and its inferred category. [Edited]
│   │   ├── storage/                                   # Encrypted local storage
│   │   │   └── secure_storage_service.dart            # ✅ Secure JWT token persistence (Keystore / Credential Vault) [Edited]
│   │   ├── theme/                                     # Feature module folder
│   │   │   └── app_theme.dart                         # ✅ Selectable accent glow presets used by the dark obsidian toggle and UI accents. [Edited]
│   │   └── utils/                                     # Feature module folder
│   │       ├── device_file_picker_helper_io.dart      # ✅ Platform channel handled by native Android code for document/file selection. [Edited]
│   │       ├── device_file_picker_helper_stub.dart    # ✅ In-memory representation of a file selected from the user's device. [Edited]
│   │       ├── device_file_picker_helper.dart         # ✅ Prompts the user to select a single file from the device and returns its [Edited]
│   │       ├── device_location_helper_io.dart         # ✅ Platform channel handled by native Android code to query GPS/network location. [Edited]
│   │       ├── device_location_helper_stub.dart       # ✅ Coordinates and metadata returned by a native platform location lookup. [Edited]
│   │       ├── device_location_helper.dart            # ✅ Resolved geographic coordinate fix along with source and optional place labels. [Edited]
│   │       ├── external_url_helper.dart               # ✅ Substrings identifying demo/placeholder links that must not be opened. [Edited]
│   │       ├── file_download_helper_io.dart           # ✅ Sanitizes `fileName` and writes `bytes` to the first writable Downloads [Edited]
│   │       ├── file_download_helper_stub.dart         # ✅ Stub implementation of `saveFileBytesLocally` for non-IO platforms; [Edited]
│   │       └── file_download_helper.dart              # ✅ Saves raw `bytes` under a sanitized `fileName` on supported native [Edited]
│   ├── features/                                      # Feature modules (active code only; empty scaffolds summarized below)
│   │   ├── academics/                                 # Feature module folder
│   │   │   ├── data/                                  # Data layer
│   │   │   │   ├── models/                            # Data models
│   │   │   │   │   └── academics_models.dart          # ✅ Lookup table mapping common HTML named entities to readable Unicode text. [Edited]
│   │   │   │   └── services/                          # API & platform services
│   │   │   │       └── academics_service.dart         # ✅ Riverpod provider that supplies the shared `AcademicsService` wired with [Edited]
│   │   │   └── presentation/                          # UI presentation layer
│   │   │       ├── screens/                           # 🎨 Screen UI pages
│   │   │       │   └── campus_academics_screen.dart   # 🎨 Main Campus Academics screen supporting both standalone and embedded modes. [Edited]
│   │   │       └── widgets/                           # 🎨 Reusable UI widgets
│   │   │           ├── academic_calendar_and_exams_widgets.dart   # 🎨 Normalized calendar item aggregating exams, deadlines, practicals, events, and classes. [Edited]
│   │   │           ├── academic_whatsapp_and_lostfound_widgets.dart   # 🎨 Opens a dialog previewing the photo attached to a `LostFoundModel` item, [Edited]
│   │   │           ├── academics_dialogs.dart         # 🎨 Shared modal form dialog shell used across all academic creation flows. [Edited]
│   │   │           ├── academics_extended_views.dart  # 🎨 Reusable empty-state placeholder card with an icon, message, and optional CTA. [Edited]
│   │   │           ├── academics_sidebar_sections.dart   # 🎨 Academic Hub Overview Bento — Clean summary + quick-launch tiles [Edited]
│   │   │           └── student_profile_full_view.dart   # 🎨 Complete 10-Section University Student Identity & Portfolio View (Mobile & Desktop). [Edited]
│   │   ├── admin/                                     # Feature module folder
│   │   │   ├── data/                                  # Data layer
│   │   │   │   └── services/                          # API & platform services
│   │   │   │       └── admin_service.dart             # ✅ Lightweight user summary model returned by the campus admin users endpoint. [Edited]
│   │   │   └── presentation/                          # UI presentation layer
│   │   │       └── views/                             # Feature module folder
│   │   │           ├── admin_console_view.dart        # 🎨 Top-level admin governance console supporting both mobile and desktop layouts. [Edited]
│   │   │           ├── admin_finance_security_tab.dart   # 🎨 Tab widget combining Finance Operations and Security & Settings sub-tabs. [Edited]
│   │   │           ├── admin_marketplace_work_tab.dart   # 🎨 Tab widget for moderating marketplace catalog entities, inspecting [Edited]
│   │   │           ├── admin_overview_health_tab.dart   # 🎨 Default overview dashboard showing platform KPIs, financial summaries, [Edited]
│   │   │           ├── admin_people_orgs_tab.dart     # 🎨 Admin tab for searching and governing users, agencies, campuses, and student ID queues. [Edited]
│   │   │           └── admin_ui_kit.dart              # ✅ Color tokens and theme-aware palette helpers shared across admin views. [Edited]
│   │   ├── auth/                                      # ✅ Login, Register, OTP, Password Reset, Google OAuth & Org Onboarding
│   │   │   ├── data/                                  # Auth API calls, models & token repository
│   │   │   │   ├── models/                            # Auth & user data models
│   │   │   │   │   ├── auth_models.dart               # ✅ Domain resolution, OTP & onboarding payloads [Edited]
│   │   │   │   │   └── user_model.dart                # ✅ Campus UserModel (role, university, profile) [Edited]
│   │   │   │   ├── services/                          # REST auth service & platform-safe Google OAuth
│   │   │   │   │   ├── auth_api_service.dart          # ✅ Login, register, OTP, password reset & domain check calls [Edited]
│   │   │   │   │   ├── google_oauth_service_io.dart   # ✅ Android deep-link & Windows loopback Google OAuth [Edited]
│   │   │   │   │   ├── google_oauth_service_stub.dart   # ✅ Flutter Web redirect Google OAuth [Edited]
│   │   │   │   │   └── google_oauth_service.dart      # ✅ Cross-platform Google OAuth entry export [Edited]
│   │   │   │   └── auth_repository.dart               # ✅ Connects Auth API endpoints to secure storage [Edited]
│   │   │   └── presentation/                          # Auth controllers, screen & UI widgets
│   │   │       ├── controllers/                       # Riverpod auth state management
│   │   │       │   └── auth_controller.dart           # ✅ Multi-step AuthController & AuthFlowController [Edited]
│   │   │       ├── screens/                           # Auth screens
│   │   │       │   └── login_screen.dart              # 🎨 Main Auth card, OTP/Reset views & Desktop split showcase [Edited]
│   │   │       └── widgets/                           # Auth UI components
│   │   │           ├── auth_form_fields.dart          # 🎨 Inputs, buttons & error/info banners [Edited]
│   │   │           ├── domain_status_banner.dart      # 🎨 University verified / admin badge banner [Edited]
│   │   │           ├── fluid_auth_backdrop.dart       # 🎨 Aurora pastel frosted glass background [Edited]
│   │   │           ├── forgot_password_flow.dart      # 🎨 Email OTP password reset widget [Edited]
│   │   │           ├── google_oauth_button.dart       # 🎨 Branded Google Sign-In button [Edited]
│   │   │           ├── otp_code_boxes.dart            # 🎨 6-digit OTP boxes with paste & auto-advance [Edited]
│   │   │           ├── password_strength_checklist.dart   # 🎨 Password strength checklist [Edited]
│   │   │           ├── segmented_pill_switch.dart     # 🎨 Login/Register & Password/OTP pill toggle [Edited]
│   │   │           └── university_onboarding_sheet.dart   # 🎨 Admin onboarding bottom sheet to create an org [Edited]
│   │   ├── chat/                                      # Feature module folder
│   │   │   ├── data/                                  # Data layer
│   │   │   │   ├── models/                            # Data models
│   │   │   │   │   └── chat_models.dart               # ✅ Represents the sender of a chat message or the peer in a direct message. [Edited]
│   │   │   │   └── services/                          # API & platform services
│   │   │   │       ├── chat_service.dart              # ✅ Provides the shared `ChatService` instance backed by `Dio` and secure JWT storage. [Edited]
│   │   │   │       └── rtc_provider_adapter.dart      # ✅ Supported real-time communication (RTC) media backends for calls. [Edited]
│   │   │   └── presentation/                          # UI presentation layer
│   │   │       ├── screens/                           # 🎨 Screen UI pages
│   │   │       │   └── campus_chat_screen.dart        # 🎨 Responsive Campus Chat / Northstar Circle screen. [Edited]
│   │   │       └── widgets/                           # 🎨 Reusable UI widgets
│   │   │           ├── adaptive_video_call_sheet.dart   # 🎨 Default microphone DSP settings shared across all adaptive call quality profiles. [Edited]
│   │   │           ├── calls_and_status_widgets.dart  # 🎨 Displays shareable/scheduled call links and a filterable call history list. [Edited]
│   │   │           ├── campus_map_viewer_screen.dart  # 🎨 Pushes `CampusMapViewerScreen` onto the navigation stack to display `lat`/`lng`. [Edited]
│   │   │           ├── commerce_event_widgets.dart    # 🎨 Resolves a raw Circle asset path or URL into a usable network or `data:` URI. [Edited]
│   │   │           ├── northstar_circle_panels.dart   # 🎨 Maps a Circle presence status code (case-insensitive) to its indicator `Color`. [Edited]
│   │   │           ├── northstar_communities_workbench.dart   # 🎨 Supported channel type identifiers when creating typed community channels. [Edited]
│   │   │           ├── rich_media_sheets.dart         # 🎨 Opens the "Share to Northstar Circle" modal bottom sheet with all attachment options. [Edited]
│   │   │           ├── voice_note_widgets.dart        # 🎨 Inline composer bar that records a voice note and uploads it to `chat`. [Edited]
│   │   │           └── whatsapp_emoji_picker.dart     # 🎨 Searchable emoji catalog entry storing a glyph, keywords, and category ID. [Edited]
│   │   ├── copilot/                                   # Feature module folder
│   │   │   ├── data/                                  # Data layer
│   │   │   │   └── models/                            # Data models
│   │   │   │       ├── atlas_animations.dart          # ✅ Facial expression displayed on Atlas's visor during an animation or reaction. [Edited]
│   │   │   │       └── mochi_settings.dart            # ✅ Conversational mood state of the copilot mascot driving ambient animations. [Edited]
│   │   │   └── presentation/                          # UI presentation layer
│   │   │       ├── screens/                           # 🎨 Screen UI pages
│   │   │       │   ├── atlas_copilot_screen.dart      # 🎨 Workspace tabs available in the desktop sidebar and mobile pill bar. [Edited]
│   │   │       │   └── mochi_copilot_sheet.dart       # 🎨 Modal bottom sheet container that hosts `AtlasCopilotScreen` at 94% height. [Edited]
│   │   │       └── widgets/                           # 🎨 Reusable UI widgets
│   │   │           ├── atlas_avatar_widget.dart       # 🎨 Callback invoked whenever Atlas starts or finishes an animated act. [Edited]
│   │   │           ├── atlas_markdown_view.dart       # 🎨 Clean, dependency-free Markdown, GFM Table, and Fenced Code renderer for Atlas AI answers. [Edited]
│   │   │           └── mochi_avatar_widget.dart       # 🎨 Interactive AI mascot widget that renders either Mochi or the Atlas persona. [Edited]
│   │   ├── dashboard/                                 # ✅ Post-login Home Hub, Bottom Nav, Cards & Starter Modules
│   │   │   └── presentation/                          # Dashboard screens & cards
│   │   │       ├── screens/                           # Dashboard pages
│   │   │       │   ├── dashboard_shell.dart           # 🎨 Top AppBar, Home/Admin/Profile tabs & Copilot sheet [Edited]
│   │   │       │   └── module_screens.dart            # 🎨 Starter screens for Academics, Channels & Freelance [Edited]
│   │   │       └── widgets/                           # Dashboard cards & overlays
│   │   │           ├── capsule_card.dart              # 🎨 Feature launcher gradient cards [Edited]
│   │   │           ├── desktop_bento_dashboard.dart   # 🎨 Desktop-width bento workspace dashboard combining a collapsible navigation [Edited]
│   │   │           ├── edge_switcher_overlay.dart     # 🎨 Right-edge slide-out quick app switcher [Edited]
│   │   │           └── mobile_pastel_home.dart        # 🎨 Mobile home screen styled with pastel bento cards, a weekly activity chart, [Edited]
│   │   ├── freelance/                                 # Feature module folder
│   │   │   ├── data/                                  # Data layer
│   │   │   │   ├── models/                            # Data models
│   │   │   │   │   └── freelance_models.dart          # ✅ Represents a student freelancer's bid submitted on a `CampusGigModel` posting. [Edited]
│   │   │   │   └── services/                          # API & platform services
│   │   │   │       └── freelance_service.dart         # ✅ Riverpod provider exposing the shared `FreelanceService` instance backed [Edited]
│   │   │   └── presentation/                          # UI presentation layer
│   │   │       ├── screens/                           # 🎨 Screen UI pages
│   │   │       │   ├── campus_freelance_screen.dart   # 🎨 Top-level Northstar freelance workspace screen supporting Freelancer, [Edited]
│   │   │       │   ├── freelancer_profile_editor_screen.dart   # 🎨 Catalog of supported external profile platforms as `(platformKey, displayLabel)` pairs. [Edited]
│   │   │       │   └── public_freelancer_profile_screen.dart   # 🎨 Public read-only view of a freelancer's portfolio, services, and reviews. [Edited]
│   │   │       └── widgets/                           # 🎨 Reusable UI widgets
│   │   │           ├── deliverable_attachments_widgets.dart   # 🎨 Normalized metadata for a single deliverable file or external link. [Edited]
│   │   │           ├── northstar_contract_room_sheet.dart   # 🎨 Opens the contract room in a draggable modal bottom sheet for `contractId`. [Edited]
│   │   │           ├── northstar_modal_sheet.dart     # 🎨 Builds a consistent rounded, theme-aware `InputDecoration` for text fields [Edited]
│   │   │           ├── northstar_role_panels.dart     # 🎨 Safely displays a `SnackBar` message when `context` is still mounted. [Edited]
│   │   │           ├── northstar_web_nav.dart         # 🎨 Represents a single clickable entry in the wide-screen Northstar sidebar. [Edited]
│   │   │           └── workflow_v2_panels.dart        # 🎨 Unified Upwork × Fiverr Mobile V2 Panel: [Edited]
│   │   └── settings/                                  # Feature module folder
│   │       └── presentation/                          # UI presentation layer
│   │           ├── screens/                           # 🎨 Screen UI pages
│   │           │   └── mochi_settings_screen.dart     # 🎨 Full-screen settings studio for configuring the AI companion and app theme. [Edited]
│   │           └── widgets/                           # 🎨 Reusable UI widgets
│   │               └── account_linking_card.dart      # 🎨 Settings card for verifying a campus identity and managing linked Gmail logins. [Edited]
│   ├── shared/                                        # Shared UI components used across screens
│   │   └── widgets/                                   # Reusable UI widgets
│   │       ├── interactive_spline_chart.dart          # 🎨 Immutable data point plotted by `InteractiveSplineChart`. [Edited]
│   │       ├── northstar_logo.dart                    # 🎨 Custom vector Northstar logo (3D tilt, 60 sparkles, 4 modes) [Edited]
│   │       ├── obsidian_moon_toggle.dart              # 🎨 3D Brushed Liquid-Chrome <-> Depressed Obsidian Crescent Pill Toggle [Edited]
│   │       └── pastel_bento_widgets.dart              # 🎨 Circular radial gauge widget matching pastel progress hero cards. [Edited]
│   └── main.dart                                      # ✅ App entry: Sentry setup, Material 3 theme, Splash & Auth gate [Edited]
├── assets/logo/                                       # 🖼️ Northstar vector SVG logo files (static, mark & 4.4s animated)
│   ├── northstar-logo-animated.svg                    # 🖼️ Exact 4.4s CSS-animated SVG (60 sparkles + comet)
│   ├── northstar-logo.svg                             # 🖼️ Static 512x512 Northstar obsidian squircle SVG
│   └── northstar-mark.svg                             # 🖼️ Transparent floating Northstar mark SVG
├── test/                                              # 🧪 Automated tests (smoke, auth UI, security hardening)
│   ├── core/                                          # Core security tests
│   │   └── security_hardening_test.dart               # 🧪 Enforces HTTPS config, allowBackup=false & safe OAuth
│   ├── academics_fixes_test.dart                      # 🧪 Tests
│   ├── academics_parity_and_profile_test.dart         # 🧪 Tests
│   ├── academics_screen_test.dart                     # 🧪 Tests
│   ├── adaptive_video_call_test.dart                  # 🧪 Tests
│   ├── admin_control_centre_test.dart                 # 🧪 Tests
│   ├── atlas_copilot_test.dart                        # 🧪 Tests (_StudentTestAuthRepo)
│   ├── auth_flow_test.dart                            # 🧪 Auth flow, OTP & onboarding widget tests
│   ├── chat_parity_test.dart                          # 🧪 Tests (_TestAuthRepository)
│   ├── chat_screen_test.dart                          # 🧪 Tests (_StubAuthRepository)
│   ├── desktop_performance_test.dart                  # 🧪 Tests (_SignedInDesktopUserRepo)
│   ├── desktop_theme_test.dart                        # 🧪 Tests (_SignedInFakeAuthRepository)
│   ├── freelance_full_profile_and_rtc_test.dart       # 🧪 Tests
│   ├── freelance_screen_test.dart                     # 🧪 Tests
│   ├── location_sharing_test.dart                     # 🧪 Tests
│   ├── mochi_settings_test.dart                       # 🧪 Tests
│   ├── university_pastel_test.dart                    # 🧪 Tests (_StudentFakeAuthRepo)
│   └── widget_test.dart                               # 🧪 App boot & login screen smoke tests
├── docs/                                              # 📘 Guides & this auto-filtered structure map
│   ├── adr/                                           # Feature module folder
│   │   └── README.md                                  # 📘 Doc: Architecture Decision Records (`campus_mobile`)
│   ├── architecture/                                  # Feature module folder
│   │   ├── atlas-copilot-pipeline.md                  # 📘 Doc: Atlas AI Copilot — System Design & Multimodal Pipeline
│   │   ├── auth-and-google-cloud.md                   # 📘 Doc: Authentication & Google Cloud Integration Architecture [Edited]
│   │   └── mobile-desktop-architecture.md             # 📘 Doc: Mobile & Desktop Architecture (`campus_mobile`) [Edited]
│   ├── dev/                                           # Developer guides
│   │   ├── local-setup.md                             # 📘 Doc: Local Setup Guide (`campus_mobile`)
│   │   └── testing-guide.md                           # 📘 Testing & APK/EXE cloud build guide
│   ├── diagrams/                                      # Feature module folder
│   │   ├── academics-sync-pipeline.mmd                # Project file [New]
│   │   ├── ai-copilot-flow.mmd                        # Project file [Edited]
│   │   ├── auth-architecture.mmd                      # Project file [Edited]
│   │   ├── auth-sequence.mmd                          # Project file [New]
│   │   ├── campus-api-modules.mmd                     # Project file [New]
│   │   ├── campus-mobile-architecture.mmd             # Project file [Edited]
│   │   ├── campus-web-capsules.mmd                    # Project file [New]
│   │   ├── database-erd.mmd                           # Project file [New]
│   │   ├── deployment-and-ci.mmd                      # Project file [New]
│   │   ├── finance-ledger-and-payouts.mmd             # Project file [New]
│   │   ├── freelance-escrow-flow.mmd                  # Project file [New]
│   │   ├── google-cloud-integrations.mmd              # Project file [New]
│   │   ├── northstar-workflow-architecture.mmd        # Project file [New]
│   │   ├── polyrepo-topology.mmd                      # Project file [New]
│   │   ├── realtime-chat-livekit.mmd                  # Project file [New]
│   │   ├── storage-and-caching-pipeline.mmd           # Project file [New]
│   │   └── system-architecture.mmd                    # Project file [New]
│   └── COMPLETE_FILE_GUIDE.md                         # 📘 Doc: Northstar Campus — Complete File-by-File Codebase Guide [New]
├── scripts/                                           # ⚙️ Automation scripts
│   ├── install_hooks.mjs                              # ⚙️ Installs pre-commit / post-checkout / post-merge git hooks
│   └── update_project_structure.mjs                   # ⚙️ Auto-updates & watches this filtered project map
├── .github/workflows/                                 # ⚙️ Cloud CI, security & APK/EXE build pipelines
│   ├── build-flutter.yml                              # ⚙️ Cloud build Android .apk & Windows .exe
│   ├── ci.yml                                         # ⚙️ PR validation (analyze, test, web build)
│   ├── label-pr.yml                                   # ⚙️ Auto-labels PRs
│   ├── release.yml                                    # ⚙️ GitHub Release binaries on tags
│   ├── security.yml                                   # ⚙️ Secret scan & client security hardening checks
│   ├── stale.yml                                      # ⚙️ Closes stale issues/PRs
│   └── sync-docs.yml                                  # ⚙️ Auto-updates this doc on PRs if files change
├── android/app/src/main/AndroidManifest.xml           # 📱 Android permissions, deep links & app name
├── android/app/src/main/res/xml/network_security_config.xml   # 🔒 Forces HTTPS (loopback allowed for OAuth)
├── windows/runner/resources/app_icon.ico              # 🖼️ Windows desktop app & taskbar icon
└── web/manifest.json                                  # 🌐 Flutter Web / PWA app icon & name config
```

> **⬜ Empty scaffold folders (auto-expand as soon as you add a `.dart` file inside):**  
> `app, core/config, core/platform, core/realtime, core/responsive, features/academics/data/repositories, features/academics/presentation/controllers, features/admin/data/models, features/admin/data/repositories, features/admin/presentation/controllers, features/admin/presentation/screens, features/admin/presentation/widgets, features/chat/data/repositories, features/chat/presentation/controllers, features/copilot/data/repositories, features/copilot/data/services, features/copilot/presentation/controllers, features/dashboard/data, features/dashboard/presentation/controllers, features/freelance/data/repositories, features/freelance/presentation/controllers, features/settings/data, features/settings/presentation/controllers`

---

## 🎨 Quick UI Editing Guide (Where to Change What)

| UI Area | File to Edit | What It Controls |
| :--- | :--- | :--- |
| **Colors & Palette** | [`lib/core/constants/app_colors.dart`](../lib/core/constants/app_colors.dart) | Primary blue, aurora pastel gradients, text, border & status colors |
| **App Theme & Splash** | [`lib/main.dart`](../lib/main.dart) | Material 3 theme, `Inter` font & branded startup splash loader |
| **Brand Logo & Animations** | [`lib/shared/widgets/northstar_logo.dart`](../lib/shared/widgets/northstar_logo.dart) | Obsidian squircle, 3D tilt, 60 sparkles & 4 animation modes |
| **Login, OTP & Register** | [`lib/features/auth/presentation/screens/login_screen.dart`](../lib/features/auth/presentation/screens/login_screen.dart) | Responsive mobile auth card & wide desktop showcase panel |
| **Auth Reusable Widgets** | `lib/features/auth/presentation/widgets/*.dart` | Pastel backdrop, OTP boxes, password checklist, OAuth button, Org sheet |
| **Home Hub & Bottom Nav** | [`lib/features/dashboard/presentation/screens/dashboard_shell.dart`](../lib/features/dashboard/presentation/screens/dashboard_shell.dart) | Top AppBar, Home / Admin / Profile tabs & AI Copilot sheet |
| **Feature Cards & Switcher** | `lib/features/dashboard/presentation/widgets/*.dart` | `CapsuleCard` gradients & slide-out `EdgeSwitcherOverlay` |
| **Module Screens** | [`lib/features/dashboard/presentation/screens/module_screens.dart`](../lib/features/dashboard/presentation/screens/module_screens.dart) | Starter UIs for Academics, Channels & Freelance |
| **App / Taskbar Icons** | `android/app/src/main/res/mipmap-*/`, `windows/runner/resources/`, `web/icons/` | Static launcher icons installed on Android, Windows & Web |
