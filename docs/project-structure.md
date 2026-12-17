# `campus_mobile` — Clean Project Map (Active Files & UI Guide)

> **Filtered live view** — shows **only your active code, assets, tests, and recent changes** (OS boilerplate & empty `.gitkeep` scaffolds are hidden automatically until you add code inside them).  
> Auto-updates via live watcher (`--watch`), Git `pre-commit` hook, and GitHub Actions [`sync-docs.yml`](../.github/workflows/sync-docs.yml).

## 🕒 Created & Edited Recently

| Status | File | What It Is For |
| :--- | :--- | :--- |
| `✏️ Edited` | [`campus_mobile_clean_export.txt`](../campus_mobile_clean_export.txt) | Project file |
| `🆕 New` | [`docs/COMPLETE_FILE_GUIDE.md`](../docs/COMPLETE_FILE_GUIDE.md) | 📘 Doc: Northstar Campus — Complete File-by-File Codebase Guide |
| `✏️ Edited` | [`docs/architecture/auth-and-google-cloud.md`](../docs/architecture/auth-and-google-cloud.md) | 📘 Doc: Authentication & Google Cloud Integration Architecture |
| `✏️ Edited` | [`docs/diagrams/auth-architecture.mmd`](../docs/diagrams/auth-architecture.mmd) | Project file |
| `✏️ Edited` | [`docs/architecture/mobile-desktop-architecture.md`](../docs/architecture/mobile-desktop-architecture.md) | 📘 Doc: Mobile & Desktop Architecture (`campus_mobile`) |
| `🆕 New` | [`docs/diagrams/academics-sync-pipeline.mmd`](../docs/diagrams/academics-sync-pipeline.mmd) | Project file |
| `✏️ Edited` | [`docs/diagrams/ai-copilot-flow.mmd`](../docs/diagrams/ai-copilot-flow.mmd) | Project file |
| `🆕 New` | [`docs/diagrams/auth-sequence.mmd`](../docs/diagrams/auth-sequence.mmd) | Project file |
| `🆕 New` | [`docs/diagrams/campus-api-modules.mmd`](../docs/diagrams/campus-api-modules.mmd) | Project file |
| `✏️ Edited` | [`docs/diagrams/campus-mobile-architecture.mmd`](../docs/diagrams/campus-mobile-architecture.mmd) | Project file |
| `🆕 New` | [`docs/diagrams/campus-web-capsules.mmd`](../docs/diagrams/campus-web-capsules.mmd) | Project file |
| `🆕 New` | [`docs/diagrams/database-erd.mmd`](../docs/diagrams/database-erd.mmd) | Project file |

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
│   │   │   ├── api_endpoints.dart                     # ✅ Backend base URL & auth/university API routes
│   │   │   └── app_colors.dart                        # 🎨 Global UI colors (primary, aurora pastels, text, borders)
│   │   ├── network/                                   # HTTP client & auth token interceptor
│   │   │   ├── api_client.dart                        # ✅ Configured Dio client provider
│   │   │   └── auth_interceptor.dart                  # ✅ Auto Bearer token attach, cookies & 401 refresh
│   │   ├── services/                                  # API & platform services
│   │   │   └── activity_tracker.dart                  # ✅ day ("Mon".."Sun") -> category ("AI","Academics","Marketplace","Communication") -> count
│   │   ├── storage/                                   # Encrypted local storage
│   │   │   └── secure_storage_service.dart            # ✅ Secure JWT token persistence (Keystore / Credential Vault)
│   │   ├── theme/                                     # Feature module folder
│   │   │   └── app_theme.dart                         # ✅ Dart module (ObsidianToggleAccent)
│   │   └── utils/                                     # Feature module folder
│   │       ├── device_file_picker_helper_io.dart      # ✅ Dart module
│   │       ├── device_file_picker_helper_stub.dart    # ✅ Dart module (PickedDeviceFile)
│   │       ├── device_file_picker_helper.dart         # ✅ Dart module
│   │       ├── device_location_helper_io.dart         # ✅ Dart module
│   │       ├── device_location_helper_stub.dart       # ✅ Dart module (PlatformLocationResult)
│   │       ├── device_location_helper.dart            # ✅ Dart module (DeviceLocationFix)
│   │       ├── external_url_helper.dart               # ✅ Dart module
│   │       ├── file_download_helper_io.dart           # ✅ Dart module
│   │       ├── file_download_helper_stub.dart         # ✅ Dart module
│   │       └── file_download_helper.dart              # ✅ Dart module
│   ├── features/                                      # Feature modules (active code only; empty scaffolds summarized below)
│   │   ├── academics/                                 # Feature module folder
│   │   │   ├── data/                                  # Data layer
│   │   │   │   ├── models/                            # Data models
│   │   │   │   │   └── academics_models.dart          # ✅ Model
│   │   │   │   └── services/                          # API & platform services
│   │   │   │       └── academics_service.dart         # ✅ Service (AcademicsService)
│   │   │   └── presentation/                          # UI presentation layer
│   │   │       ├── screens/                           # 🎨 Screen UI pages
│   │   │       │   └── campus_academics_screen.dart   # 🎨 Screen UI (CampusAcademicsScreen)
│   │   │       └── widgets/                           # 🎨 Reusable UI widgets
│   │   │           ├── academic_calendar_and_exams_widgets.dart   # 🎨 UI widget (_AgendaEntry)
│   │   │           ├── academic_whatsapp_and_lostfound_widgets.dart   # 🎨 UI widget
│   │   │           ├── academics_dialogs.dart         # 🎨 UI widget
│   │   │           ├── academics_extended_views.dart  # 🎨 UI widget (_EmptyStateCard)
│   │   │           ├── academics_sidebar_sections.dart   # 🎨 Academic Hub Overview Bento — Clean summary + quick-launch tiles
│   │   │           └── student_profile_full_view.dart   # 🎨 Complete 10-Section University Student Identity & Portfolio View (Mobile & Desktop)
│   │   ├── admin/                                     # Feature module folder
│   │   │   ├── data/                                  # Data layer
│   │   │   │   └── services/                          # API & platform services
│   │   │   │       └── admin_service.dart             # ✅ Service (AdminUserRow)
│   │   │   └── presentation/                          # UI presentation layer
│   │   │       └── views/                             # Feature module folder
│   │   │           ├── admin_console_view.dart        # 🎨 Widget (AdminConsoleView)
│   │   │           ├── admin_finance_security_tab.dart   # 🎨 Widget (AdminFinanceSecurityTab)
│   │   │           ├── admin_marketplace_work_tab.dart   # 🎨 Widget (AdminMarketplaceWorkTab)
│   │   │           ├── admin_overview_health_tab.dart   # 🎨 Widget (AdminOverviewHealthTab)
│   │   │           ├── admin_people_orgs_tab.dart     # 🎨 Widget (AdminPeopleOrgsTab)
│   │   │           └── admin_ui_kit.dart              # 🎨 Widget (AdminUiTokens)
│   │   ├── auth/                                      # ✅ Login, Register, OTP, Password Reset, Google OAuth & Org Onboarding
│   │   │   ├── data/                                  # Auth API calls, models & token repository
│   │   │   │   ├── models/                            # Auth & user data models
│   │   │   │   │   ├── auth_models.dart               # ✅ Domain resolution, OTP & onboarding payloads
│   │   │   │   │   └── user_model.dart                # ✅ Campus UserModel (role, university, profile)
│   │   │   │   ├── services/                          # REST auth service & platform-safe Google OAuth
│   │   │   │   │   ├── auth_api_service.dart          # ✅ Login, register, OTP, password reset & domain check calls
│   │   │   │   │   ├── google_oauth_service_io.dart   # ✅ Android deep-link & Windows loopback Google OAuth
│   │   │   │   │   ├── google_oauth_service_stub.dart   # ✅ Flutter Web redirect Google OAuth
│   │   │   │   │   └── google_oauth_service.dart      # ✅ Cross-platform Google OAuth entry export
│   │   │   │   └── auth_repository.dart               # ✅ Connects Auth API endpoints to secure storage
│   │   │   └── presentation/                          # Auth controllers, screen & UI widgets
│   │   │       ├── controllers/                       # Riverpod auth state management
│   │   │       │   └── auth_controller.dart           # ✅ Multi-step AuthController & AuthFlowController
│   │   │       ├── screens/                           # Auth screens
│   │   │       │   └── login_screen.dart              # 🎨 Main Auth card, OTP/Reset views & Desktop split showcase
│   │   │       └── widgets/                           # Auth UI components
│   │   │           ├── auth_form_fields.dart          # 🎨 Inputs, buttons & error/info banners
│   │   │           ├── domain_status_banner.dart      # 🎨 University verified / admin badge banner
│   │   │           ├── fluid_auth_backdrop.dart       # 🎨 Aurora pastel frosted glass background
│   │   │           ├── forgot_password_flow.dart      # 🎨 Email OTP password reset widget
│   │   │           ├── google_oauth_button.dart       # 🎨 Branded Google Sign-In button
│   │   │           ├── otp_code_boxes.dart            # 🎨 6-digit OTP boxes with paste & auto-advance
│   │   │           ├── password_strength_checklist.dart   # 🎨 Password strength checklist
│   │   │           ├── segmented_pill_switch.dart     # 🎨 Login/Register & Password/OTP pill toggle
│   │   │           └── university_onboarding_sheet.dart   # 🎨 Admin onboarding bottom sheet to create an org
│   │   ├── chat/                                      # Feature module folder
│   │   │   ├── data/                                  # Data layer
│   │   │   │   ├── models/                            # Data models
│   │   │   │   │   └── chat_models.dart               # ✅ Model (ChatSenderModel)
│   │   │   │   └── services/                          # API & platform services
│   │   │   │       ├── chat_service.dart              # ✅ Service (ChatService)
│   │   │   │       └── rtc_provider_adapter.dart      # ✅ Dart module (RtcProviderKind)
│   │   │   └── presentation/                          # UI presentation layer
│   │   │       ├── screens/                           # 🎨 Screen UI pages
│   │   │       │   └── campus_chat_screen.dart        # 🎨 Screen UI (CampusChatScreen)
│   │   │       └── widgets/                           # 🎨 Reusable UI widgets
│   │   │           ├── adaptive_video_call_sheet.dart   # 🎨 UI widget
│   │   │           ├── calls_and_status_widgets.dart  # 🎨 UI widget (FlutterCallsHistoryAndLinksSection)
│   │   │           ├── campus_map_viewer_screen.dart  # 🎨 Screen UI (CampusMapViewerScreen)
│   │   │           ├── commerce_event_widgets.dart    # 🎨 UI widget
│   │   │           ├── northstar_circle_panels.dart   # 🎨 UI widget
│   │   │           ├── northstar_communities_workbench.dart   # 🎨 UI widget
│   │   │           ├── rich_media_sheets.dart         # 🎨 UI widget
│   │   │           ├── voice_note_widgets.dart        # 🎨 UI widget (FlutterVoiceRecorderBar)
│   │   │           └── whatsapp_emoji_picker.dart     # 🎨 UI widget (_EmojiItem)
│   │   ├── copilot/                                   # Feature module folder
│   │   │   ├── data/                                  # Data layer
│   │   │   │   └── models/                            # Data models
│   │   │   │       ├── atlas_animations.dart          # ✅ Dart module (AtlasExpression)
│   │   │   │       └── mochi_settings.dart            # ✅ Dart module (MochiMood)
│   │   │   └── presentation/                          # UI presentation layer
│   │   │       ├── screens/                           # 🎨 Screen UI pages
│   │   │       │   ├── atlas_copilot_screen.dart      # 🎨 Screen UI (AtlasSidebarSection)
│   │   │       │   └── mochi_copilot_sheet.dart       # 🎨 Screen UI (MochiCopilotSheet)
│   │   │       └── widgets/                           # 🎨 Reusable UI widgets
│   │   │           ├── atlas_avatar_widget.dart       # 🎨 UI widget (_EmojiParticle)
│   │   │           ├── atlas_markdown_view.dart       # 🎨 Clean, dependency-free Markdown, GFM Table, and Fenced Code renderer for Atlas AI answers.
│   │   │           └── mochi_avatar_widget.dart       # 🎨 UI widget (MochiAvatarWidget)
│   │   ├── dashboard/                                 # ✅ Post-login Home Hub, Bottom Nav, Cards & Starter Modules
│   │   │   └── presentation/                          # Dashboard screens & cards
│   │   │       ├── screens/                           # Dashboard pages
│   │   │       │   ├── dashboard_shell.dart           # 🎨 Top AppBar, Home/Admin/Profile tabs & Copilot sheet
│   │   │       │   └── module_screens.dart            # 🎨 Starter screens for Academics, Channels & Freelance
│   │   │       └── widgets/                           # Dashboard cards & overlays
│   │   │           ├── capsule_card.dart              # 🎨 Feature launcher gradient cards
│   │   │           ├── desktop_bento_dashboard.dart   # 🎨 UI widget (DesktopBentoDashboard)
│   │   │           ├── edge_switcher_overlay.dart     # 🎨 Right-edge slide-out quick app switcher
│   │   │           └── mobile_pastel_home.dart        # 🎨 UI widget (MobilePastelHome)
│   │   ├── freelance/                                 # Feature module folder
│   │   │   ├── data/                                  # Data layer
│   │   │   │   ├── models/                            # Data models
│   │   │   │   │   └── freelance_models.dart          # ✅ Model (GigProposalModel)
│   │   │   │   └── services/                          # API & platform services
│   │   │   │       └── freelance_service.dart         # ✅ Service (FreelanceService)
│   │   │   └── presentation/                          # UI presentation layer
│   │   │       ├── screens/                           # 🎨 Screen UI pages
│   │   │       │   ├── campus_freelance_screen.dart   # 🎨 Screen UI (CampusFreelanceScreen)
│   │   │       │   ├── freelancer_profile_editor_screen.dart   # 🎨 Screen UI
│   │   │       │   └── public_freelancer_profile_screen.dart   # 🎨 Screen UI (PublicFreelancerProfileScreen)
│   │   │       └── widgets/                           # 🎨 Reusable UI widgets
│   │   │           ├── deliverable_attachments_widgets.dart   # 🎨 UI widget (DeliverableAttachmentItem)
│   │   │           ├── northstar_contract_room_sheet.dart   # 🎨 UI widget (NorthstarContractRoomPanel)
│   │   │           ├── northstar_modal_sheet.dart     # 🎨 Clean rounded white/dark modal card replacing dated Material AlertDialogs.
│   │   │           ├── northstar_role_panels.dart     # 🎨 UI widget (NorthstarClientPanel)
│   │   │           ├── northstar_web_nav.dart         # 🎨 UI widget (NorthstarSidebarItem)
│   │   │           └── workflow_v2_panels.dart        # 🎨 Unified Upwork × Fiverr Mobile V2 Panel:
│   │   └── settings/                                  # Feature module folder
│   │       └── presentation/                          # UI presentation layer
│   │           ├── screens/                           # 🎨 Screen UI pages
│   │           │   └── mochi_settings_screen.dart     # 🎨 Screen UI (MochiSettingsScreen)
│   │           └── widgets/                           # 🎨 Reusable UI widgets
│   │               └── account_linking_card.dart      # 🎨 UI widget (AccountLinkingCard)
│   ├── shared/                                        # Shared UI components used across screens
│   │   └── widgets/                                   # Reusable UI widgets
│   │       ├── interactive_spline_chart.dart          # 🎨 GPU-accelerated 60/120fps Interactive Smooth Bezier Area + Pillar Bar Chart.
│   │       ├── northstar_logo.dart                    # 🎨 Custom vector Northstar logo (3D tilt, 60 sparkles, 4 modes)
│   │       ├── obsidian_moon_toggle.dart              # 🎨 3D Brushed Liquid-Chrome <-> Depressed Obsidian Crescent Pill Toggle
│   │       └── pastel_bento_widgets.dart              # 🎨 Circular radial gauge widget matching pastel progress hero cards.
│   └── main.dart                                      # ✅ App entry: Sentry setup, Material 3 theme, Splash & Auth gate
├── assets/logo/                                       # 🖼️ Northstar vector SVG logo files (static, mark & 4.4s animated)
│   ├── northstar-logo-animated.svg                    # 🖼️ Exact 4.4s CSS-animated SVG (60 sparkles + comet)
│   ├── northstar-logo.svg                             # 🖼️ Static 512x512 Northstar obsidian squircle SVG
│   └── northstar-mark.svg                             # 🖼️ Transparent floating Northstar mark SVG
├── test/                                              # 🧪 Automated tests (smoke, auth UI, security hardening)
│   ├── core/                                          # Core security tests
│   │   └── security_hardening_test.dart               # 🧪 Enforces HTTPS config, allowBackup=false & safe OAuth [Edited]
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
