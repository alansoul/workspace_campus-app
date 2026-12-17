// ============================================================================
// campus_freelance_screen.dart
// Purpose: Main Northstar freelance workspace screen for gigs, marketplace
//          briefs, escrow contracts, wallet/GST payouts, and role consoles.
// Role in app: Connects `freelanceServiceProvider`, `authControllerProvider`,
//              and `adminServiceProvider` into a responsive UI that switches
//              between a drawer + stacked mobile view (< 900px) and a persistent
//              sidebar + split-pane desktop workspace (>= 900px).
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../admin/data/services/admin_service.dart';
import '../../../admin/presentation/views/admin_console_view.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/models/freelance_models.dart';
import '../../data/services/freelance_service.dart';
import '../widgets/northstar_contract_room_sheet.dart';
import '../widgets/northstar_modal_sheet.dart';
import '../widgets/northstar_role_panels.dart';
import '../widgets/northstar_web_nav.dart';
import '../widgets/workflow_v2_panels.dart';

/// Top-level Northstar freelance workspace screen supporting Freelancer,
/// Client, Agency, Marketplace, and Admin views.
///
/// Accepts optional `user` and `isAdminCapable` overrides (for example from a
/// parent shell or widget tests); otherwise reads the signed-in user from
/// `authControllerProvider`.
class CampusFreelanceScreen extends ConsumerStatefulWidget {
  /// Creates the responsive freelance workspace screen.
  const CampusFreelanceScreen({super.key, this.user, this.isAdminCapable});

  /// Optional pre-resolved user object; falls back to `authControllerProvider`.
  final dynamic user;

  /// Optional override granting access to the Admin workspace mode and console.
  final bool? isAdminCapable;

  /// Creates the mutable state managing active tabs, filters, and timers.
  @override
  ConsumerState<CampusFreelanceScreen> createState() =>
      _CampusFreelanceScreenState();
}

/// State for `CampusFreelanceScreen` handling workspace navigation, dialog
/// flows, responsive layouts, and silent background data refreshes.
class _CampusFreelanceScreenState extends ConsumerState<CampusFreelanceScreen>
    with WidgetsBindingObserver {
  /// Periodic timer that silently syncs gigs, contracts, and wallet data while app is in foreground.
  Timer? _autoRefreshTimer;

  /// Tracks whether the Flutter app is currently in the foreground so background polling pauses.
  bool _isForeground = true;

  /// Selected sub-tab inside the Wallet/Finance view:
  /// `0` = Earnings & 10% Split, `1` = Transactions & GST, `2` = Payouts & Withdraw.
  int _walletSubTab = 0;

  /// Returns `true` when running inside Flutter's widget test harness so
  /// background timers and live auth syncs are skipped safely.
  static bool _isTestBinding() =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  /// Initializes lifecycle observation, aligns the starting tab with the
  /// service's active workspace mode, and starts background polling.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Map the persisted workspace mode from `FreelanceService` to the initial
    // content tab index so the user lands in the matching role view.
    final initialMode = ref.read(freelanceServiceProvider).activeWorkspaceMode;
    switch (initialMode) {
      case 'CLIENT':
        _activeTab = 4;
        break;
      case 'AGENCY':
        _activeTab = 6;
        break;
      case 'ADMIN':
        _activeTab = 8;
        break;
      default:
        _activeTab = 0;
        break;
    }

    // Avoid starting an indefinite periodic timer during widget tests, which
    // would fail Flutter's "timers still pending" teardown assertion.
    if (!_isTestBinding()) {
      _autoRefreshTimer = Timer.periodic(const Duration(seconds: 60), (_) {
        if (!mounted || !_isForeground) return;
        ref.read(freelanceServiceProvider).refreshSilently();
      });
    }
  }

  /// Refreshes freelance workspace state when the app returns to foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed && !_isTestBinding() && mounted) {
      ref.read(freelanceServiceProvider).refreshSilently();
    }
  }

  /// Primary Northstar emerald accent color used for active states and CTAs.
  static const _nsEmerald = Color(0xFF0F9D68);

  /// Darker emerald shade used for high-contrast text and progress indicators.
  static const _nsEmeraldDeep = Color(0xFF0B7A50);

  /// Returns the screen canvas background color adapted for light/dark mode.
  Color _nsCanvas(BuildContext ctx) =>
      AppColors.isDark(ctx) ? const Color(0xFF090E1A) : const Color(0xFFF4F6FC);

  /// Returns the elevated card surface color adapted for light/dark mode.
  Color _nsCard(BuildContext ctx) =>
      AppColors.isDark(ctx) ? const Color(0xFF111827) : Colors.white;

  /// Returns the hairline border color used around cards and dividers.
  Color _nsBorder(BuildContext ctx) => AppColors.isDark(ctx)
      ? Colors.white.withValues(alpha: 0.10)
      : const Color(0xFFE5E7EB);

  /// Returns the soft emerald pill/banner tint for badges and settled cards.
  Color _nsEmeraldSoft(BuildContext ctx) =>
      AppColors.isDark(ctx) ? const Color(0xFF122C20) : const Color(0xFFDCFCE7);

  /// Returns readable emerald foreground text color for the active brightness.
  Color _nsEmeraldText(BuildContext ctx) =>
      AppColors.isDark(ctx) ? const Color(0xFF34D399) : _nsEmeraldDeep;

  /// Returns neutral pill background color for category and skill tags.
  Color _nsChipBg(BuildContext ctx) =>
      AppColors.isDark(ctx) ? const Color(0xFF1E293B) : const Color(0xFFF4F4F5);

  /// Supported campus and marketplace work categories shown in filter strips
  /// and job/gig creation dropdowns.
  static const _categories = [
    'All',
    'Fullstack',
    'UI/UX Design',
    'Mobile App',
    'Smart Contract',
    'Code Bounty',
    'Software & Web Development',
    'AI, Data Science & Analytics',
    'Design, UI/UX & Branding',
    'Video Editing, Motion & Photography',
    'Writing, Copywriting & Translation',
    'Digital Marketing, SEO & Social Media',
    'Tutoring, Research & Academic Help',
    'Finance, Accounting & Legal Docs',
    'Business Ops, VA & Data Entry',
    'CAD, 3D & Hardware Engineering',
    'Events, Campus Logistics & General Work',
  ];

  /// Controller driving live search filtering across gigs, jobs, and contracts.
  final TextEditingController _searchController = TextEditingController();

  /// Active main section index across Freelancer, Marketplace, Client, Agency,
  /// Admin, and V2 workflows.
  int _activeTab = 0; // 0: Gigs/Dashboard, 1: Contracts, 2: Marketplace, 3: Wallet/Finance, 4: Client, 5: Talent, 6: Agency, 7: Profile/Insights, 8: Admin, 9: Services/V2

  /// Active sub-tab passed into `NorthstarWorkflowV2Panel` when `_activeTab == 9`.
  int _v2SubTab = 0;

  /// Whether the shell is currently in Marketplace discovery mode rather than
  /// a role's operational workspace.
  bool _isMarketplaceView = false;

  /// Identifier of the highlighted sidebar/tab-strip destination item.
  String _selectedNavId = 'fr_dashboard';

  /// Currently selected category filter chip (`'All'` shows every category).
  String _selectedCategory = 'All';

  /// Contract ID currently selected in the desktop split-pane contracts view.
  String? _selectedContractId;

  /// Whether Marketplace brief listings are filtered to bookmarked items only.
  bool _savedJobsOnly = false;

  /// Resets Marketplace view and jumps `_activeTab` and `_selectedNavId` to
  /// the default landing destination for the given workspace `mode`.
  void _syncSelectionForMode(String mode) {
    _isMarketplaceView = false;
    switch (mode) {
      case 'CLIENT':
        _activeTab = 4;
        _selectedNavId = 'cli_dashboard';
        break;
      case 'AGENCY':
        _activeTab = 6;
        _selectedNavId = 'ag_overview';
        break;
      case 'ADMIN':
        _activeTab = 8;
        _selectedNavId = 'adm_console';
        break;
      default:
        _activeTab = 0;
        _selectedNavId = 'fr_dashboard';
        break;
    }
  }

  /// Applies navigation state changes when a user selects a `NorthstarSidebarItem`
  /// from either the desktop sidebar, mobile drawer, or horizontal tab strip.
  void _selectSidebarItem(FreelanceService service, NorthstarSidebarItem item) {
    // "Post Project" items navigate to the Client workspace and immediately open
    // the Marketplace Brief creation modal instead of just switching tabs.
    if (item.isPostProject) {
      setState(() {
        _isMarketplaceView = false;
        _selectedNavId = item.id;
        _activeTab = 4;
      });
      _openCreateContractDialog(service);
      return;
    }
    setState(() {
      _selectedNavId = item.id;
      _isMarketplaceView = item.isMarketplaceView;
      _activeTab = item.tab;
      if (item.v2SubTab != null) _v2SubTab = item.v2SubTab!;
      if (item.walletSubTab != null) _walletSubTab = item.walletSubTab!;
      if (item.savedOnly != null) _savedJobsOnly = item.savedOnly!;
    });
  }

  /// Cancels the auto-refresh timer, unregisters the lifecycle observer, and
  /// disposes text controllers.
  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  /// Opens a modal dialog for publishing an open peer-to-peer campus gig via
  /// `FreelanceService.postGig`.
  Future<void> _openPostGigDialog(FreelanceService service) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final budgetCtrl = TextEditingController(text: '3500');
    final customCatCtrl = TextEditingController();
    String category = 'Fullstack';
    String? err;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => NorthstarModalCard(
          title: 'Post Campus Gig',
          subtitle: 'Publish an open freelance gig across verified peers.',
          icon: Icons.work_outline_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Gig title',
                  hintText: 'e.g. Video Edit, Poster Design, or Flutter App',
                ),
              ),
              const SizedBox(height: 10),
              // Category dropdown offers preset domains plus a custom free-text option.
              DropdownButtonFormField<String>(
                initialValue: category,
                isExpanded: true,
                items: [
                  ..._categories
                      .where((c) => c != 'All')
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text(c, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                  const DropdownMenuItem(
                    value: '__CUSTOM__',
                    child: Text('Other (Enter custom work type)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setDialogState(() => category = v);
                },
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Category (any work type)',
                ),
              ),
              // Reveal custom category input only when the user picks "Other".
              if (category == '__CUSTOM__') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: customCatCtrl,
                  decoration: northstarFieldDecoration(
                    ctx,
                    labelText: 'Custom work category',
                    hintText: 'e.g. Photography, Accounting, CAD Drafting',
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: budgetCtrl,
                keyboardType: TextInputType.number,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Budget (₹)',
                  hintText: 'Minimum 50',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Deliverable scope',
                  hintText:
                      'Stack, milestone timeline, and acceptance checks...',
                ),
              ),
              if (err != null) ...[
                const SizedBox(height: 10),
                Text(
                  err!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      // Validate required fields and minimum ₹50 budget before submitting.
                      final budget = int.tryParse(budgetCtrl.text.trim()) ?? 0;
                      if (titleCtrl.text.trim().isEmpty ||
                          descCtrl.text.trim().isEmpty ||
                          budget < 50) {
                        setDialogState(() {
                          err = 'Provide title, scope, and budget >= ₹50.';
                        });
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      // Fall back to General Work if the custom category field was left blank.
                      final resolvedCategory = category == '__CUSTOM__'
                          ? (customCatCtrl.text.trim().isEmpty
                                ? 'Events, Campus Logistics & General Work'
                                : customCatCtrl.text.trim())
                          : category;
                      final error = await service.postGig(
                        title: titleCtrl.text,
                        description: descCtrl.text,
                        budget: budget,
                        category: resolvedCategory,
                      );
                      if (!ctx.mounted) return;
                      if (error == null) {
                        Navigator.of(ctx).pop();
                        setState(() => _activeTab = 0);
                      } else {
                        // Surface server/validation errors inline without closing the modal.
                        setDialogState(() {
                          saving = false;
                          err = error;
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Publish'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    descCtrl.dispose();
    budgetCtrl.dispose();
  }

  /// Opens a modal dialog to publish a Marketplace project brief with escrow
  /// protection.
  ///
  /// Optional `prefillTitle`, `prefillCategory`, `prefillDesc`, and
  /// `prefillBudget` let gig cards convert directly into a marketplace brief.
  Future<void> _openCreateContractDialog(
    FreelanceService service, {
    String? prefillTitle,
    String? prefillCategory,
    String? prefillDesc,
    int? prefillBudget,
  }) async {
    final titleCtrl = TextEditingController(text: prefillTitle ?? '');
    final descCtrl = TextEditingController(text: prefillDesc ?? '');
    final budgetCtrl = TextEditingController(
      text: (prefillBudget ?? 6000).toString(),
    );
    final customCatCtrl = TextEditingController();
    // Pre-select the passed category only if it matches a known preset option.
    String category =
        _categories.contains(prefillCategory) && prefillCategory != 'All'
        ? prefillCategory!
        : 'Fullstack';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => NorthstarModalCard(
          title: 'Publish Marketplace Brief',
          subtitle:
              'Create a detailed client project brief with escrow protection.',
          icon: Icons.campaign_outlined,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Project title (min 5 chars)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                isExpanded: true,
                items: [
                  ..._categories
                      .where((c) => c != 'All')
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text(c, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                  const DropdownMenuItem(
                    value: '__CUSTOM__',
                    child: Text('Other (Enter custom work type)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setDialogState(() => category = v);
                },
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Category (any work type)',
                ),
              ),
              if (category == '__CUSTOM__') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: customCatCtrl,
                  decoration: northstarFieldDecoration(
                    ctx,
                    labelText: 'Custom work category',
                    hintText: 'e.g. Voiceover, Legal Review, Interior 3D',
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: budgetCtrl,
                keyboardType: TextInputType.number,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Escrow budget (₹)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Deliverable summary (min 20 chars)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                // Enforce minimum brief lengths expected by the marketplace API.
                final titleText = titleCtrl.text.trim();
                final descText = descCtrl.text.trim();
                if (titleText.length < 5 || descText.length < 20) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Enter at least 5 chars for title and 20 chars for deliverable summary.',
                      ),
                    ),
                  );
                  return;
                }
                final resolvedCategory = category == '__CUSTOM__'
                    ? (customCatCtrl.text.trim().isEmpty
                          ? 'Events, Campus Logistics & General Work'
                          : customCatCtrl.text.trim())
                    : category;
                final budget = int.tryParse(budgetCtrl.text.trim()) ?? 6000;
                final err = await service.publishMarketplaceJob(
                  title: titleText,
                  description: descText,
                  category: resolvedCategory,
                  budgetMinRupees: budget,
                  budgetMaxRupees: budget,
                );
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
                if (err != null) {
                  if (mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(err)));
                  }
                } else if (mounted) {
                  // Switch to Marketplace tab so the newly published brief is visible.
                  setState(() => _activeTab = 2);
                }
              },
              child: const Text('Publish Brief'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    descCtrl.dispose();
    budgetCtrl.dispose();
  }

  /// Opens a proposal submission modal for a Marketplace `job` brief.
  Future<void> _openMarketplaceApplyDialog(
    FreelanceService service,
    MarketplaceJobModel job,
  ) async {
    // Default the proposed bid to the job's upper budget bound when positive.
    final bidCtrl = TextEditingController(
      text: (job.budgetMaxRupees > 0 ? job.budgetMaxRupees : 5000).toString(),
    );
    final letterCtrl = TextEditingController();
    final daysCtrl = TextEditingController(text: '7');

    await showDialog<void>(
      context: context,
      builder: (ctx) => NorthstarModalCard(
        title: 'Apply: ${job.title}',
        subtitle: 'Send your bid, timeline, and pitch directly into escrow.',
        icon: Icons.send_rounded,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: bidCtrl,
              keyboardType: TextInputType.number,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Proposed bid (₹)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: daysCtrl,
              keyboardType: TextInputType.number,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Delivery timeline (days)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: letterCtrl,
              maxLines: 3,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Cover pitch (min 20 chars)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () async {
              // Require a meaningful pitch before calling the proposal endpoint.
              final letter = letterCtrl.text.trim();
              if (letter.length < 20) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Cover pitch must be at least 20 characters.',
                    ),
                  ),
                );
                return;
              }
              final bid = int.tryParse(bidCtrl.text.trim()) ?? 5000;
              final days = int.tryParse(daysCtrl.text.trim()) ?? 7;
              final err = await service.submitJobProposal(
                jobId: job.id,
                bidRupees: bid,
                coverLetter: letter,
                deliveryDays: days,
              );
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(err ?? 'Proposal submitted cleanly.')),
                );
              }
            },
            child: const Text('Submit Pitch'),
          ),
        ],
      ),
    );
    bidCtrl.dispose();
    letterCtrl.dispose();
    daysCtrl.dispose();
  }

  /// Opens a bidding modal for an open campus `gig` via
  /// `FreelanceService.submitProposal`.
  Future<void> _openSubmitProposalDialog(
    FreelanceService service,
    CampusGigModel gig,
  ) async {
    final bidCtrl = TextEditingController(text: gig.budget.toString());
    final coverCtrl = TextEditingController();
    final daysCtrl = TextEditingController(text: '5');
    bool saving = false;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => NorthstarModalCard(
          title: 'Bid on ${gig.title}',
          subtitle: 'Propose your price, delivery days, and approach.',
          icon: Icons.gavel_outlined,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: bidCtrl,
                keyboardType: TextInputType.number,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Bid Amount (₹)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: daysCtrl,
                keyboardType: TextInputType.number,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Delivery Days',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: coverCtrl,
                maxLines: 3,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Cover Letter / Approach',
                ),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(
                  err!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (coverCtrl.text.trim().isEmpty) {
                        setDialogState(
                          () => err = 'Enter a short proposal note.',
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      // Fall back to the gig's listed budget/5 days if inputs are non-numeric.
                      final error = await service.submitProposal(
                        gigId: gig.id,
                        bidAmount:
                            int.tryParse(bidCtrl.text.trim()) ?? gig.budget,
                        coverLetter: coverCtrl.text,
                        deliveryDays: int.tryParse(daysCtrl.text.trim()) ?? 5,
                      );
                      if (!ctx.mounted) return;
                      if (error == null) {
                        Navigator.pop(ctx);
                      } else {
                        setDialogState(() {
                          saving = false;
                          err = error;
                        });
                      }
                    },
              child: const Text('Submit Bid'),
            ),
          ],
        ),
      ),
    );
    bidCtrl.dispose();
    coverCtrl.dispose();
    daysCtrl.dispose();
  }

  /// Opens the modal bottom sheet for inspecting milestones and messages on
  /// mobile layouts for `contractId`.
  void _openContractDetailSheet(String contractId) {
    openContractRoomSheet(context, contractId);
  }

  /// Opens a modal ticket form routed to `adminServiceProvider.submitSupportTicket`.
  Future<void> _openSupportTicketDialog() async {
    final subjectCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var category = 'GENERAL';
    var priority = 'MEDIUM';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => NorthstarModalCard(
          title: 'Help & Support Ticket',
          subtitle:
              'Route escrow, contract, or verification questions to Support.',
          icon: Icons.support_agent_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: subjectCtrl,
                decoration: northstarFieldDecoration(ctx, labelText: 'Subject'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                minLines: 3,
                maxLines: 5,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Describe issue (min 10 chars)',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: northstarFieldDecoration(
                        ctx,
                        labelText: 'Category',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'GENERAL',
                          child: Text('General'),
                        ),
                        DropdownMenuItem(
                          value: 'ESCROW',
                          child: Text('Escrow & Payouts'),
                        ),
                        DropdownMenuItem(
                          value: 'CONTRACT',
                          child: Text('Contract Dispute'),
                        ),
                        DropdownMenuItem(
                          value: 'ACCOUNT',
                          child: Text('Account & KYC'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setModalState(() => category = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: priority,
                      decoration: northstarFieldDecoration(
                        ctx,
                        labelText: 'Priority',
                      ),
                      items: const [
                        DropdownMenuItem(value: 'LOW', child: Text('LOW')),
                        DropdownMenuItem(
                          value: 'MEDIUM',
                          child: Text('MEDIUM'),
                        ),
                        DropdownMenuItem(value: 'HIGH', child: Text('HIGH')),
                      ],
                      onChanged: (v) {
                        if (v != null) setModalState(() => priority = v);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                // Ignore taps until subject (>= 4 chars) and description (>= 10 chars) pass.
                if (subjectCtrl.text.trim().length < 4 ||
                    descCtrl.text.trim().length < 10) {
                  return;
                }
                final err = await ref
                    .read(adminServiceProvider)
                    .submitSupportTicket(
                      subject: subjectCtrl.text,
                      description: descCtrl.text,
                      category: category,
                      priority: priority,
                    );
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      err ?? 'Support ticket submitted to Platform Control.',
                    ),
                  ),
                );
                if (ctx.mounted && err == null) Navigator.of(ctx).pop();
              },
              child: const Text('Submit Ticket'),
            ),
          ],
        ),
      ),
    );
    subjectCtrl.dispose();
    descCtrl.dispose();
  }

  /// Switches the user's active workspace role (`FREELANCER`, `CLIENT`,
  /// `AGENCY`, or `ADMIN`) across `FreelanceService` and `authControllerProvider`.
  Future<void> _switchWorkspaceMode(
    FreelanceService service,
    String mode,
  ) async {
    // Route directly to the Agency creation view if the user has no organizations yet.
    if (mode == 'AGENCY' && service.organizations.isEmpty) {
      setState(() => _syncSelectionForMode('AGENCY'));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Create your first Agency organization to activate Agency mode.',
            ),
          ),
        );
      }
      return;
    }
    // Under widget tests, update local state immediately without calling network endpoints.
    if (_isTestBinding()) {
      service.activeWorkspaceMode = mode;
      setState(() => _syncSelectionForMode(mode));
      return;
    }
    final err = await service.switchWorkspaceMode(mode);
    // Keep the auth controller's cached workspace mode in sync; best-effort only.
    if (!WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      try {
        await ref
            .read(authControllerProvider.notifier)
            .switchWorkspaceMode(mode);
      } catch (_) {}
    }
    if (!mounted) return;
    if (err != null) {
      // If the backend rejects Agency mode due to a missing org, still open tab 6
      // so the user can create their first Agency right away.
      if (mode == 'AGENCY' && err.toLowerCase().contains('agency')) {
        setState(() => _activeTab = 6);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Create your first Agency organization to activate Agency mode.',
            ),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    setState(() {
      _syncSelectionForMode(mode);
    });
  }

  Widget _buildHeroBanner(
    BuildContext context,
    FreelanceService service,
    FreelanceMetrics metrics,
  ) {
    final isDark = AppColors.isDark(context);
    final mode = service.activeWorkspaceMode;
    final activeContractsCount = service.contracts
        .where((c) => c.status != 'COMPLETED' && c.status != 'RELEASED')
        .length;

    final String studioTitle;
    final String studioBadge;
    final String studioSubtitle;
    if (_isMarketplaceView) {
      studioTitle = 'Northstar Marketplace';
      studioBadge = 'Services · Jobs · Talent';
      studioSubtitle = 'Discover 3-tier services, open project briefs, and verified specialists across your campus and globally.';
    } else if (mode == 'CLIENT' || _activeTab == 4) {
      studioTitle = 'Client Hiring Console';
      studioBadge = 'Hiring & Purchases';
      studioSubtitle = 'Post project briefs, buy 3-tier services, shortlist applicants, and settle escrow invoices.';
    } else if (mode == 'AGENCY' || _activeTab == 6) {
      studioTitle = 'Agency & Team Studio';
      studioBadge = 'Team Revenue Splits';
      studioSubtitle = 'Manage team permissions, project assignments, revenue share basis points, and shared rooms.';
    } else {
      studioTitle = 'Freelancer Workspace';
      studioBadge = 'Seller Studio & Payouts';
      studioSubtitle = 'Find work, publish 3-tier services, deliver milestone orders, and withdraw GST-verified earnings.';
    }

    final List<
      ({
        String label,
        String value,
        String hint,
        Color bg,
        Color border,
        IconData icon,
      })
    >
    kpiCards = _isMarketplaceView
        ? [
            (
              label: '3-Tier Services',
              value: 'Explore',
              hint: 'Ready-to-buy packages',
              bg: isDark ? const Color(0xFF102A20) : const Color(0xFFDCFCE7),
              border: isDark
                  ? const Color(0xFF1E4D3A)
                  : const Color(0xFFBBF7D0),
              icon: Icons.storefront_outlined,
            ),
            (
              label: 'Open Briefs',
              value: 'Projects',
              hint: '${service.marketplaceJobs.length} live briefs',
              bg: isDark ? const Color(0xFF10253A) : const Color(0xFFE0F2FE),
              border: isDark
                  ? const Color(0xFF1F4568)
                  : const Color(0xFFBAE6FD),
              icon: Icons.work_outline_rounded,
            ),
            (
              label: 'Verified Specialists',
              value: 'Talent',
              hint: '${service.publicTalent.length} roster profiles',
              bg: isDark ? const Color(0xFF1A1F3D) : const Color(0xFFE0E7FF),
              border: isDark
                  ? const Color(0xFF2E386E)
                  : const Color(0xFFC7D2FE),
              icon: Icons.people_outline_rounded,
            ),
            (
              label: 'Saved Discovery',
              value:
                  '${service.savedJobIds.length + service.savedTalentUserIds.length}',
              hint: 'Services, jobs & talent',
              bg: isDark ? const Color(0xFF281A3D) : const Color(0xFFF3E8FF),
              border: isDark
                  ? const Color(0xFF472F6E)
                  : const Color(0xFFE9D5FF),
              icon: Icons.bookmark_border_rounded,
            ),
          ]
        : mode == 'CLIENT'
        ? [
            (
              label: 'Published jobs',
              value: '${service.myJobs.length}',
              hint: 'Open briefs',
              bg: isDark ? const Color(0xFF102A20) : const Color(0xFFDCFCE7),
              border: isDark
                  ? const Color(0xFF1E4D3A)
                  : const Color(0xFFBBF7D0),
              icon: Icons.work_outline_rounded,
            ),
            (
              label: 'Active contracts',
              value: '$activeContractsCount',
              hint: '${service.contracts.length} total',
              bg: isDark ? const Color(0xFF10253A) : const Color(0xFFE0F2FE),
              border: isDark
                  ? const Color(0xFF1F4568)
                  : const Color(0xFFBAE6FD),
              icon: Icons.description_outlined,
            ),
            (
              label: 'Applicants loaded',
              value: '${service.selectedJobProposals.length}',
              hint: 'Shortlist queue',
              bg: isDark ? const Color(0xFF1A1F3D) : const Color(0xFFE0E7FF),
              border: isDark
                  ? const Color(0xFF2E386E)
                  : const Color(0xFFC7D2FE),
              icon: Icons.groups_outlined,
            ),
            (
              label: 'Payments & invoices',
              value: '${service.payments.length}/${service.invoices.length}',
              hint: 'Escrow ledger',
              bg: isDark ? const Color(0xFF281A3D) : const Color(0xFFF3E8FF),
              border: isDark
                  ? const Color(0xFF472F6E)
                  : const Color(0xFFE9D5FF),
              icon: Icons.credit_card_outlined,
            ),
          ]
        : [
            (
              label: 'Available balance',
              value: '₹${service.financeSummary.availableRupees}',
              hint: 'Ready to withdraw',
              bg: isDark ? const Color(0xFF102A20) : const Color(0xFFDCFCE7),
              border: isDark
                  ? const Color(0xFF1E4D3A)
                  : const Color(0xFFBBF7D0),
              icon: Icons.account_balance_wallet_outlined,
            ),
            (
              label: 'Withdrawn total',
              value: '₹${service.financeSummary.withdrawnRupees}',
              hint: 'Bank / UPI settled',
              bg: isDark ? const Color(0xFF10253A) : const Color(0xFFE0F2FE),
              border: isDark
                  ? const Color(0xFF1F4568)
                  : const Color(0xFFBAE6FD),
              icon: Icons.attach_money_rounded,
            ),
            (
              label: 'Active contracts',
              value: '$activeContractsCount',
              hint: '${metrics.settledContractsCount} settled',
              bg: isDark ? const Color(0xFF1A1F3D) : const Color(0xFFE0E7FF),
              border: isDark
                  ? const Color(0xFF2E386E)
                  : const Color(0xFFC7D2FE),
              icon: Icons.work_outline_rounded,
            ),
            (
              label: 'Proposals sent',
              value: '${service.myProposals.length}',
              hint: '${metrics.openGigsCount} gigs open',
              bg: isDark ? const Color(0xFF281A3D) : const Color(0xFFF3E8FF),
              border: isDark
                  ? const Color(0xFF472F6E)
                  : const Color(0xFFE9D5FF),
              icon: Icons.description_outlined,
            ),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [const Color(0xFF111827), const Color(0xFF162033)]
                  : [const Color(0xFFFFFFFF), const Color(0xFFF3F6FF)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _nsBorder(context)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        studioTitle,
                        style: TextStyle(
                          color: AppColors.textMain(context),
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.4,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _nsEmeraldSoft(context),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          studioBadge,
                          style: TextStyle(
                            color: _nsEmeraldText(context),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textMain(context),
                          side: BorderSide(color: _nsBorder(context)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            setState(() => _syncSelectionForMode(mode));
                          }
                        },
                        icon: const Icon(Icons.arrow_back_rounded, size: 14),
                        label: const Text(
                          'Dashboard',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                      if (!_isMarketplaceView)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _nsEmeraldText(context),
                            side: const BorderSide(color: _nsEmerald),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => setState(() {
                            _isMarketplaceView = true;
                            _activeTab = 2;
                            _selectedNavId = 'mkt_explore';
                          }),
                          icon: const Icon(Icons.explore_outlined, size: 14),
                          label: const Text(
                            'Explore Marketplace →',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _nsEmerald,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => setState(() {
                            _syncSelectionForMode(mode);
                          }),
                          icon: const Icon(
                            Icons.work_outline_rounded,
                            size: 14,
                          ),
                          label: const Text(
                            'Manage Work →',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                studioSubtitle,
                style: TextStyle(
                  color: AppColors.textMuted(context),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: kpiCards.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: isWide ? 4 : 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: isWide ? 96 : 84,
              ),
              itemBuilder: (_, idx) {
                final c = kpiCards[idx];
                return Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white70
                                    : const Color(0xFF374151),
                              ),
                            ),
                          ),
                          Icon(
                            c.icon,
                            size: 15,
                            color: isDark
                                ? Colors.white70
                                : const Color(0xFF4B5563),
                          ),
                        ],
                      ),
                      Text(
                        c.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isWide ? 20 : 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.4,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        c.hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: isDark
                              ? Colors.white60
                              : const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: _nsCard(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _nsBorder(context)),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isMarketplaceView
                        ? 'Welcome to Northstar Marketplace'
                        : mode == 'CLIENT'
                        ? 'Client Hiring Overview'
                        : 'Freelancer Workspace Overview',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMain(context),
                    ),
                  ),
                  Text(
                    _isMarketplaceView
                        ? 'Browse ready-to-buy service packages, open project briefs, or verified talent.'
                        : mode == 'CLIENT'
                        ? 'Review applicants, fund milestones & track escrow orders.'
                        : 'Contracts, milestones, proposals & verified GST payouts.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _isMarketplaceView
                    ? [
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: isDark
                                ? Colors.white
                                : const Color(0xFF0F172A),
                            foregroundColor: isDark
                                ? const Color(0xFF0F172A)
                                : Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => setState(() {
                            _activeTab = 2;
                            _selectedNavId = 'mkt_jobs';
                          }),
                          child: const Text(
                            'Browse Jobs',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => setState(() {
                            _activeTab = 5;
                            _selectedNavId = 'mkt_talent';
                          }),
                          child: const Text(
                            'Find Talent',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _nsEmeraldText(context),
                            side: const BorderSide(color: _nsEmerald),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () =>
                              setState(() => _syncSelectionForMode(mode)),
                          child: const Text(
                            'Manage Work →',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ]
                    : [
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: isDark
                                ? Colors.white
                                : const Color(0xFF0F172A),
                            foregroundColor: isDark
                                ? const Color(0xFF0F172A)
                                : Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => setState(() {
                            if (mode == 'CLIENT') {
                              _openCreateContractDialog(service);
                            } else {
                              _isMarketplaceView = true;
                              _activeTab = 2;
                              _selectedNavId = 'mkt_explore';
                            }
                          }),
                          child: Text(
                            mode == 'CLIENT' ? 'Post a Project' : 'Find Work',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => setState(() {
                            _v2SubTab = 0;
                            _activeTab = 9;
                            _selectedNavId = mode == 'CLIENT'
                                ? 'cli_services'
                                : 'fr_services';
                          }),
                          child: Text(
                            mode == 'CLIENT'
                                ? 'Browse Services'
                                : 'My Services',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => setState(() {
                            _activeTab = 1;
                            _selectedNavId = mode == 'CLIENT'
                                ? 'cli_contracts'
                                : 'fr_contracts';
                          }),
                          child: Text(
                            'Active Contracts (${service.contracts.length})',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => setState(() {
                            _walletSubTab = mode == 'CLIENT' ? 1 : 2;
                            _activeTab = 3;
                            _selectedNavId = mode == 'CLIENT'
                                ? 'cli_billing'
                                : 'fr_withdraw';
                          }),
                          child: Text(
                            mode == 'CLIENT'
                                ? 'Billing & Invoices'
                                : 'Withdrawals (₹${service.financeSummary.availableRupees})',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField(BuildContext context) {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      style: TextStyle(color: AppColors.textMain(context)),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: AppColors.card(context),
        prefixIcon: const Icon(Icons.search_rounded, size: 18),
        hintText: 'Search campus gigs, contracts, or peers...',
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: AppColors.cardBorder(context)),
        ),
      ),
    );
  }

  Widget _buildCategoryStrip() {
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    if (isWide) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _categories.map((cat) {
          final selected = _selectedCategory == cat;
          return ChoiceChip(
            label: Text(cat),
            selected: selected,
            onSelected: (_) => setState(() => _selectedCategory = cat),
          );
        }).toList(),
      );
    }
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(right: 20),
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, idx) {
          final cat = _categories[idx];
          final selected = _selectedCategory == cat;
          return ChoiceChip(
            label: Text(cat),
            selected: selected,
            onSelected: (_) => setState(() => _selectedCategory = cat),
          );
        },
      ),
    );
  }

  Widget _buildContractCard(
    BuildContext context,
    EscrowContractModel contract, {
    bool isSelected = false,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: contract.isSettled
              ? _nsEmeraldSoft(context)
              : _nsCard(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? _nsEmerald : _nsBorder(context),
            width: isSelected ? 1.6 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _nsChipBg(context),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      contract.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMain(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '₹${contract.totalAmount}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _nsEmerald,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              contract.title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textMain(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              contract.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textMuted(context),
              ),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: contract.progress,
              minHeight: 6,
              borderRadius: BorderRadius.circular(8),
              backgroundColor: Colors.black.withValues(alpha: 0.08),
              color: contract.isSettled ? _nsEmerald : _nsEmeraldDeep,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Client: ${contract.clientName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    contract.isSettled
                        ? 'Settled (${contract.completedMilestones}/${contract.milestones.length})'
                        : 'Escrow Locked (${contract.completedMilestones}/${contract.milestones.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _nsEmeraldDeep,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildOpenGigsWidgets(
    BuildContext context,
    FreelanceService service,
    List<CampusGigModel> visibleGigs,
  ) {
    if (service.isLoadingGigs) {
      return const [
        Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (visibleGigs.isEmpty) {
      return [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.cardBorder(context)),
          ),
          child: Column(
            children: [
              Icon(
                Icons.work_history_outlined,
                size: 36,
                color: AppColors.textMuted(context),
              ),
              const SizedBox(height: 10),
              Text(
                service.errorMessage ?? 'No open gigs match this filter yet.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMain(context),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _openPostGigDialog(service),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Post Campus Gig'),
              ),
            ],
          ),
        ),
      ];
    }

    return visibleGigs
        .map(
          (gig) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _nsEmeraldSoft(context),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          gig.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: _nsEmeraldDeep,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '₹${gig.budget}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMain(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  gig.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMain(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  gig.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted(context),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${gig.clientName} • ${gig.proposalCount} bids',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => _openSubmitProposalDialog(service, gig),
                      child: const Text('Bid'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () {
                        if (gig.proposals.isNotEmpty) {
                          service
                              .acceptProposal(gig.id, gig.proposals.first.id)
                              .then((err) {
                                if (!context.mounted) return;
                                if (err == null) {
                                  setState(() => _activeTab = 1);
                                } else {
                                  _openCreateContractDialog(
                                    service,
                                    prefillTitle: gig.title,
                                    prefillCategory: gig.category,
                                    prefillDesc: gig.description,
                                    prefillBudget: gig.budget,
                                  );
                                }
                              });
                        } else {
                          _openCreateContractDialog(
                            service,
                            prefillTitle: gig.title,
                            prefillCategory: gig.category,
                            prefillDesc: gig.description,
                            prefillBudget: gig.budget,
                          );
                        }
                      },
                      child: const Text('Start Escrow'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        )
        .toList();
  }

  List<Widget> _buildMarketplaceWidgets(
    BuildContext context,
    FreelanceService service,
    String q,
  ) {
    final visibleJobs = service.marketplaceJobs.where((job) {
      if (_savedJobsOnly && !service.savedJobIds.contains(job.id)) {
        return false;
      }
      if (_selectedCategory != 'All' &&
          !job.category.toLowerCase().contains(
            _selectedCategory.toLowerCase(),
          )) {
        return false;
      }
      if (q.isEmpty) return true;
      return job.title.toLowerCase().contains(q) ||
          job.description.toLowerCase().contains(q) ||
          job.requiredSkills.any((s) => s.toLowerCase().contains(q));
    }).toList();

    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilterChip(
            selected: _savedJobsOnly,
            label: Text('Saved (${service.savedJobIds.length})'),
            avatar: const Icon(Icons.bookmark_rounded, size: 16),
            onSelected: (v) => setState(() => _savedJobsOnly = v),
          ),
          ActionChip(
            avatar: const Icon(Icons.add_circle_outline_rounded, size: 16),
            label: const Text('Publish Brief'),
            onPressed: () => _openCreateContractDialog(service),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (visibleJobs.isEmpty)
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.cardBorder(context)),
          ),
          child: const Text(
            'No global or campus marketplace briefs match this filter yet. Pull to refresh or publish a new brief.',
            textAlign: TextAlign.center,
          ),
        )
      else
        ...visibleJobs.map((job) {
          final isSaved = service.savedJobIds.contains(job.id);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _nsEmeraldSoft(context),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${job.visibilityScope} · ${job.category}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _nsEmeraldDeep,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (job.matchScore != null)
                      Text(
                        '${job.matchScore}% match',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.success,
                        ),
                      ),
                    IconButton(
                      tooltip: isSaved ? 'Remove bookmark' : 'Save brief',
                      onPressed: () async {
                        final err = await service.toggleSaveJob(job.id);
                        if (!context.mounted) return;
                        if (err != null) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(err)));
                        }
                      },
                      icon: Icon(
                        isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: isSaved
                            ? _nsEmerald
                            : AppColors.textMuted(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  job.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  job.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted(context),
                  ),
                ),
                if (job.requiredSkills.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: job.requiredSkills
                        .take(5)
                        .map(
                          (skill) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _nsChipBg(context),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              skill,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMain(context),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Budget: ₹${job.budgetMinRupees} – ₹${job.budgetMaxRupees} · ${job.proposalCount} proposals',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Builder(
                      builder: (ctx) {
                        final currentUserId =
                            (ref
                                .watch(authControllerProvider)
                                .valueOrNull
                                ?.id ??
                            '');
                        final isOwnJob =
                            currentUserId.isNotEmpty &&
                            job.clientId == currentUserId;
                        final alreadyApplied = service.myProposals.any(
                          (p) =>
                              p.jobId == job.id &&
                              p.status != 'WITHDRAWN' &&
                              p.status != 'DECLINED' &&
                              p.status != 'EXPIRED',
                        );
                        if (isOwnJob) {
                          return OutlinedButton(
                            onPressed: () => setState(() => _activeTab = 4),
                            child: const Text('Your Brief'),
                          );
                        }
                        if (alreadyApplied) {
                          return FilledButton.tonal(
                            onPressed: null,
                            child: const Text('Proposal Sent'),
                          );
                        }
                        return FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _nsEmerald,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () =>
                              _openMarketplaceApplyDialog(service, job),
                          child: const Text('Apply'),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
    ];
  }

  bool _matchesActiveWalletRole(
    Map<String, dynamic> row,
    String mode,
    String? currentUserId,
  ) {
    if (currentUserId == null || currentUserId.isEmpty) return true;
    final contract = row['contract'];
    if (contract is! Map<String, dynamic>) return true;
    final clientId = contract['clientId']?.toString();
    final freelancerId = contract['freelancerId']?.toString();
    if (mode == 'CLIENT' && clientId != null && clientId.isNotEmpty) {
      return clientId == currentUserId;
    }
    if (mode != 'CLIENT' && freelancerId != null && freelancerId.isNotEmpty) {
      return freelancerId == currentUserId;
    }
    return true;
  }

  List<Widget> _buildWalletWidgets(
    BuildContext context,
    FreelanceService service, {
    String? currentUserId,
  }) {
    final mode = service.activeWorkspaceMode;
    final scopedInvoices = service.invoices
        .where((inv) => _matchesActiveWalletRole(inv, mode, currentUserId))
        .toList();
    final scopedPayments = service.payments
        .where((p) => _matchesActiveWalletRole(p, mode, currentUserId))
        .toList();

    final earnedRupees = service.analytics.totalEarnedMinor ~/ 100;
    final spentRupees = service.analytics.totalSpentMinor ~/ 100;
    final totalGrossMinor = scopedInvoices.fold<int>(
      0,
      (sum, inv) =>
          sum +
          ((inv['totalMinor'] as num?)?.toInt() ??
              (inv['totalAmountMinor'] as num?)?.toInt() ??
              0),
    );
    final totalFeeMinor = scopedInvoices.fold<int>(
      0,
      (sum, inv) => sum + ((inv['platformFeeMinor'] as num?)?.toInt() ?? 0),
    );
    final totalNetMinor = totalGrossMinor > totalFeeMinor
        ? totalGrossMinor - totalFeeMinor
        : 0;

    return [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mode == 'CLIENT'
              ? AppColors.pastelSky(context)
              : AppColors.pastelMint(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _nsBorder(context)),
        ),
        child: Row(
          children: [
            Icon(
              mode == 'CLIENT'
                  ? Icons.receipt_long_outlined
                  : Icons.account_balance_wallet_outlined,
              size: 18,
              color: AppColors.inkNavy,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mode == 'CLIENT'
                    ? 'CLIENT BILLING & ESCROW SPEND — Showing only contracts funded as Client'
                    : 'FREELANCER EARNINGS & PAYOUTS — Showing only earnings settled to you',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.inkNavy,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: const Text('Earnings & 10% Split'),
            selected: _walletSubTab == 0,
            onSelected: (_) => setState(() => _walletSubTab = 0),
          ),
          ChoiceChip(
            label: Text('Transactions & GST (${scopedInvoices.length})'),
            selected: _walletSubTab == 1,
            onSelected: (_) => setState(() => _walletSubTab = 1),
          ),
          ChoiceChip(
            label: const Text('Payouts & Withdraw'),
            selected: _walletSubTab == 2,
            onSelected: (_) => setState(() => _walletSubTab = 2),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (_walletSubTab == 0) ...[
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.cardBorder(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Earnings & 90/10 Commission Breakdown',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text('Gross Settled: ₹${totalGrossMinor ~/ 100}'),
              Text('Platform Commission (10%): ₹${totalFeeMinor ~/ 100}'),
              Text('Net Specialist Settlement (90%): ₹${totalNetMinor ~/ 100}'),
              const SizedBox(height: 6),
              Text(
                'Available Balance: ₹${service.financeSummary.availableRupees} · Withdrawn: ₹${service.financeSummary.withdrawnRupees}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _nsEmeraldDeep,
                ),
              ),
              if (earnedRupees > 0 || spentRupees > 0) ...[
                const SizedBox(height: 8),
                Text(
                  mode == 'CLIENT'
                      ? 'Client Spend: ₹$spentRupees'
                      : 'Lifetime Earned: ₹$earnedRupees',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ] else if (_walletSubTab == 2) ...[
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.cardBorder(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Payout Accounts & Bank / UPI Withdrawals',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                'Available Balance: ₹${service.financeSummary.availableRupees}',
              ),
              Text(
                'Withdrawn Total: ₹${service.financeSummary.withdrawnRupees}',
              ),
              Text(
                'Linked Payout Accounts: ${service.financeSummary.providerAccountCount}',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () async {
                      final err = await service.registerSandboxPayoutAccount(
                        'acc_mobile_${DateTime.now().millisecondsSinceEpoch}',
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            err ?? 'Sandbox payout account linked.',
                          ),
                        ),
                      );
                    },
                    child: const Text('Link Sandbox Bank'),
                  ),
                  FilledButton(
                    onPressed: service.financeSummary.availableRupees > 0
                        ? () async {
                            final err = await service.requestWithdrawal(
                              service.financeSummary.availableRupees,
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  err ?? 'Withdrawal submitted to ledger.',
                                ),
                              ),
                            );
                          }
                        : null,
                    child: const Text('Withdraw Available'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ] else ...[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.cardBorder(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Payment Orders (${scopedPayments.length})',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (scopedPayments.isEmpty)
                Text(
                  'Milestone escrow payments & captures will appear here.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted(context),
                  ),
                )
              else
                ...scopedPayments.map((p) {
                  final amountMinor = (p['amountMinor'] as num?)?.toInt() ?? 0;
                  final provider = (p['provider'] ?? 'ESCROW').toString();
                  final status = (p['status'] ?? 'PENDING').toString();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$provider · $status',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        Text(
                          '₹${amountMinor ~/ 100}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.cardBorder(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'GST Invoices (${scopedInvoices.length})',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (scopedInvoices.isEmpty)
                Text(
                  'Invoices auto-generate whenever escrow milestones settle.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted(context),
                  ),
                )
              else
                ...scopedInvoices.map((inv) {
                  final numStr = (inv['invoiceNumber'] ?? inv['id'] ?? 'INV')
                      .toString();
                  final totalMinor =
                      (inv['totalMinor'] as num?)?.toInt() ??
                      (inv['totalAmountMinor'] as num?)?.toInt() ??
                      (inv['amountMinor'] as num?)?.toInt() ??
                      0;
                  final feeMinor =
                      (inv['platformFeeMinor'] as num?)?.toInt() ?? 0;
                  final taxMinor =
                      (inv['taxMinor'] as num?)?.toInt() ??
                      (inv['taxAmountMinor'] as num?)?.toInt() ??
                      0;
                  final netMinor = totalMinor > feeMinor
                      ? totalMinor - feeMinor
                      : 0;
                  final subtitle = feeMinor > 0
                      ? '$numStr · Fee ₹${feeMinor ~/ 100} · Net ₹${netMinor ~/ 100}'
                      : '$numStr · Tax ₹${taxMinor ~/ 100}';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        Text(
                          '₹${totalMinor ~/ 100}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _buildRolePanelWidgets(FreelanceService service) {
    switch (_activeTab) {
      case 4:
        return [
          NorthstarClientPanel(
            onPostJobPressed: () => _openCreateContractDialog(service),
            onContractCreated: () => setState(() => _activeTab = 1),
          ),
        ];
      case 5:
        return const [NorthstarTalentPanel()];
      case 6:
        return const [NorthstarAgencyPanel()];
      case 7:
        return const [NorthstarInsightsProfilePanel()];
      case 9:
        return [NorthstarWorkflowV2Panel(initialSubTab: _v2SubTab)];
      default:
        return const [];
    }
  }

  Widget _buildSidebarPanel(
    BuildContext context,
    FreelanceService service,
    bool isAdmin, {
    bool inDrawer = false,
  }) {
    final card = _nsCard(context);
    final border = _nsBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    final activeBg = _nsEmerald;
    final activeSoft = _nsEmeraldSoft(context);

    final modeSpecs = [
      ('FREELANCER', 'Freelancer', Icons.laptop_mac_rounded),
      ('CLIENT', 'Client', Icons.business_center_outlined),
      ('AGENCY', 'Agency', Icons.groups_rounded),
      if (isAdmin) ('ADMIN', 'Admin', Icons.admin_panel_settings_outlined),
    ];

    final groups = buildWebParitySidebarGroups(
      service: service,
      isMarketplaceView: _isMarketplaceView,
      isAdmin: isAdmin,
    );

    return Container(
      width: 268,
      decoration: BoxDecoration(
        color: card,
        border: inDrawer ? null : Border(right: BorderSide(color: border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_isMarketplaceView) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _nsCanvas(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Workspace role',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: textMuted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _nsEmeraldSoft(context),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: activeBg,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Live',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: activeBg,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            mainAxisSpacing: 6,
                            crossAxisSpacing: 6,
                            childAspectRatio: 2.55,
                            children: modeSpecs.map((spec) {
                              final selected =
                                  service.activeWorkspaceMode == spec.$1;
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  if (inDrawer) Navigator.of(context).pop();
                                  _switchWorkspaceMode(service, spec.$1);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected ? activeBg : card,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: selected ? activeBg : border,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        spec.$3,
                                        size: 13.5,
                                        color: selected
                                            ? Colors.white
                                            : textMain,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          spec.$2,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: selected
                                                ? Colors.white
                                                : textMain,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _nsCanvas(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Ready to manage work?',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: textMain,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Jump directly to your operational workspace for contracts, orders, or billing.',
                            style: TextStyle(fontSize: 10.5, color: textMuted),
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF0F172A),
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () {
                              if (inDrawer) Navigator.of(context).pop();
                              setState(
                                () => _syncSelectionForMode(
                                  service.activeWorkspaceMode,
                                ),
                              );
                            },
                            child: const Text(
                              'Manage Work →',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  for (final group in groups) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
                      child: Text(
                        group.heading,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: textMuted,
                        ),
                      ),
                    ),
                    for (final item in group.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () {
                            if (inDrawer) Navigator.of(context).pop();
                            _selectSidebarItem(service, item);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedNavId == item.id
                                  ? activeBg
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  item.icon,
                                  size: 16,
                                  color: _selectedNavId == item.id
                                      ? Colors.white
                                      : textMuted,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: _selectedNavId == item.id
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: _selectedNavId == item.id
                                          ? Colors.white
                                          : textMain,
                                    ),
                                  ),
                                ),
                                if (item.badge != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _selectedNavId == item.id
                                          ? Colors.white.withValues(alpha: 0.22)
                                          : activeSoft,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      item.badge!,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: _selectedNavId == item.id
                                            ? Colors.white
                                            : _nsEmeraldText(context),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            decoration: BoxDecoration(
              color: card,
              border: Border(top: BorderSide(color: border)),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Help & Support',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: () {
                    if (inDrawer) Navigator.of(context).pop();
                    _openSupportTicketDialog();
                  },
                  icon: Icon(
                    Icons.help_outline_rounded,
                    size: 18,
                    color: textMuted,
                  ),
                ),
                IconButton(
                  tooltip: 'Profile & Settings',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: () {
                    if (inDrawer) Navigator.of(context).pop();
                    setState(() {
                      _isMarketplaceView = false;
                      _activeTab = 7;
                      _selectedNavId = 'fr_profile';
                    });
                  },
                  icon: Icon(
                    Icons.settings_outlined,
                    size: 18,
                    color: textMuted,
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () {
                        if (inDrawer) Navigator.of(context).pop();
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        } else {
                          setState(
                            () => _syncSelectionForMode(
                              service.activeWorkspaceMode,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.arrow_back_rounded, size: 15),
                      label: const Text(
                        'Dashboard',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopStage(
    BuildContext context,
    FreelanceService service,
    FreelanceMetrics metrics,
    List<CampusGigModel> visibleGigs,
    List<EscrowContractModel> visibleContracts,
    String q,
    dynamic user,
  ) {
    if (_activeTab == 8) {
      return AdminConsoleView(
        user: user,
        onBackToDashboard: () {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            setState(() => _activeTab = 0);
          }
        },
      );
    }

    if (_activeTab == 1) {
      final selectedContract =
          visibleContracts
              .where((c) => c.id == _selectedContractId)
              .firstOrNull ??
          visibleContracts.firstOrNull;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSearchField(context),
            const SizedBox(height: 10),
            _buildCategoryStrip(),
            const SizedBox(height: 14),
            Expanded(
              child: visibleContracts.isEmpty
                  ? Center(
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppColors.card(context),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: AppColors.cardBorder(context),
                          ),
                        ),
                        child: const Text(
                          'No active escrow contracts yet. Accepted proposals provision contracts and private chat channels automatically.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 4,
                          child: ListView(
                            children: visibleContracts
                                .map(
                                  (c) => _buildContractCard(
                                    context,
                                    c,
                                    isSelected: selectedContract?.id == c.id,
                                    onTap: () => setState(
                                      () => _selectedContractId = c.id,
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 6,
                          child: selectedContract != null
                              ? NorthstarContractRoomPanel(
                                  key: ValueKey(selectedContract.id),
                                  contractId: selectedContract.id,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: service.fetchGigs,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_activeTab == 0 ||
                _activeTab == 2 ||
                _activeTab == 3 ||
                _activeTab == 4 ||
                _activeTab == 6) ...[
              _buildHeroBanner(context, service, metrics),
              const SizedBox(height: 14),
            ],
            if (_activeTab == 0 || _activeTab == 2) ...[
              _buildSearchField(context),
              const SizedBox(height: 10),
              _buildCategoryStrip(),
              const SizedBox(height: 14),
            ],
            if (_activeTab == 0)
              ..._buildOpenGigsWidgets(context, service, visibleGigs)
            else if (_activeTab == 2)
              ..._buildMarketplaceWidgets(context, service, q)
            else if (_activeTab == 3)
              ..._buildWalletWidgets(
                context,
                service,
                currentUserId: user?.id as String?,
              )
            else
              ..._buildRolePanelWidgets(service),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileModeSwitcher(FreelanceService service, bool isAdmin) {
    final border = _nsBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    final modeSpecs = [
      ('FREELANCER', 'Freelancer', Icons.laptop_mac_rounded),
      ('CLIENT', 'Client', Icons.business_center_outlined),
      ('AGENCY', 'Agency', Icons.groups_rounded),
      if (isAdmin) ('ADMIN', 'Admin', Icons.admin_panel_settings_outlined),
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _nsCard(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Workspace role',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: textMuted,
            ),
          ),
          const SizedBox(height: 8),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.1,
            children: modeSpecs.map((spec) {
              final selected = service.activeWorkspaceMode == spec.$1;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _switchWorkspaceMode(service, spec.$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: selected ? _nsEmerald : _nsCanvas(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: selected ? _nsEmerald : border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        spec.$3,
                        size: 14,
                        color: selected ? Colors.white : textMain,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          spec.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : textMain,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileTabStrip(FreelanceService service, bool isAdmin) {
    final items = buildWebParitySidebarGroups(
      service: service,
      isMarketplaceView: _isMarketplaceView,
      isAdmin: isAdmin,
    ).expand((g) => g.items).toList();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final item in items) ...[
            _ModeTab(
              label: item.badge != null
                  ? '${item.label} (${item.badge})'
                  : item.label,
              selected:
                  _selectedNavId == item.id ||
                  (_selectedNavId.isEmpty && _activeTab == item.tab),
              onTap: () => _selectSidebarItem(service, item),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildMobileBody(
    BuildContext context,
    FreelanceService service,
    FreelanceMetrics metrics,
    List<CampusGigModel> visibleGigs,
    List<EscrowContractModel> visibleContracts,
    String q,
    bool isAdmin,
    dynamic user,
  ) {
    if (_activeTab == 8) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildMobileModeSwitcher(service, isAdmin),
                const SizedBox(height: 10),
                _buildMobileTabStrip(service, isAdmin),
              ],
            ),
          ),
          Expanded(
            child: AdminConsoleView(
              user: user,
              onBackToDashboard: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  setState(() => _activeTab = 0);
                }
              },
            ),
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: service.fetchGigs,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildMobileModeSwitcher(service, isAdmin),
            const SizedBox(height: 10),
            if (_activeTab == 0 ||
                _activeTab == 2 ||
                _activeTab == 3 ||
                _activeTab == 4 ||
                _activeTab == 6) ...[
              _buildHeroBanner(context, service, metrics),
              const SizedBox(height: 12),
            ],
            if (_activeTab == 0 || _activeTab == 1 || _activeTab == 2) ...[
              _buildSearchField(context),
              const SizedBox(height: 10),
            ],
            _buildMobileTabStrip(service, isAdmin),
            const SizedBox(height: 10),
            if (_activeTab == 0 || _activeTab == 1 || _activeTab == 2) ...[
              _buildCategoryStrip(),
              const SizedBox(height: 14),
            ] else
              const SizedBox(height: 6),
            if (_activeTab == 0)
              ..._buildOpenGigsWidgets(context, service, visibleGigs)
            else if (_activeTab == 1) ...[
              if (visibleContracts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.card(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.cardBorder(context)),
                  ),
                  child: const Text(
                    'No active escrow contracts yet. Accepted proposals provision contracts and private chat channels automatically.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ...visibleContracts.map(
                (c) => _buildContractCard(
                  context,
                  c,
                  onTap: () => _openContractDetailSheet(c.id),
                ),
              ),
            ] else if (_activeTab == 2)
              ..._buildMarketplaceWidgets(context, service, q)
            else if (_activeTab == 3)
              ..._buildWalletWidgets(
                context,
                service,
                currentUserId: user?.id as String?,
              )
            else
              ..._buildRolePanelWidgets(service),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(freelanceServiceProvider);
    final isTestEnv = WidgetsBinding.instance.runtimeType.toString().contains(
      'Test',
    );
    final authUser =
        widget.user ??
        (isTestEnv ? null : ref.watch(authControllerProvider).valueOrNull);
    final isAdmin =
        (widget.isAdminCapable == true) ||
        AdminService.hasAdminRole(
          authUser?.role as String?,
          isAdminCapable: authUser?.isAdminCapable == true,
        ) ||
        service.activeWorkspaceMode == 'ADMIN';

    final metrics = computeFreelanceMetrics(service.contracts, service.gigs);
    final q = _searchController.text.trim().toLowerCase();

    final visibleGigs = service.gigs.where((g) {
      if (_selectedCategory != 'All' && g.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return g.title.toLowerCase().contains(q) ||
          g.description.toLowerCase().contains(q) ||
          g.clientName.toLowerCase().contains(q);
    }).toList();

    final authUserId = authUser?.id as String?;
    final visibleContracts = service.contracts.where((c) {
      if (service.activeWorkspaceMode == 'CLIENT' &&
          authUserId != null &&
          c.clientId != null &&
          c.clientId != authUserId) {
        return false;
      }
      if (service.activeWorkspaceMode == 'FREELANCER' &&
          authUserId != null &&
          c.freelancerId != null &&
          c.freelancerId != authUserId) {
        return false;
      }
      if (_selectedCategory != 'All' && c.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return c.title.toLowerCase().contains(q) ||
          c.clientName.toLowerCase().contains(q);
    }).toList();

    final String appBarTitle = _isMarketplaceView
        ? 'Northstar Marketplace'
        : switch (service.activeWorkspaceMode) {
            'CLIENT' => 'Client Workspace',
            'AGENCY' => 'Agency Studio',
            'ADMIN' => 'Northstar Admin',
            _ => 'Freelancer Workspace',
          };
    final String appBarPill = _isMarketplaceView
        ? 'Services · Jobs'
        : switch (service.activeWorkspaceMode) {
            'CLIENT' => 'Hiring & Purchases',
            'AGENCY' => 'Revenue Splits',
            'ADMIN' => 'Control Centre',
            _ => 'Seller Studio',
          };

    final isWideScreen = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      backgroundColor: _nsCanvas(context),
      drawer: isWideScreen
          ? null
          : Drawer(
              backgroundColor: _nsCard(context),
              child: SafeArea(
                child: _buildSidebarPanel(
                  context,
                  service,
                  isAdmin,
                  inDrawer: true,
                ),
              ),
            ),
      appBar: AppBar(
        backgroundColor: _nsCard(context),
        foregroundColor: AppColors.textMain(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: !isWideScreen
            ? Builder(
                builder: (ctx) => IconButton(
                  tooltip: 'Workspace sections',
                  icon: const Icon(Icons.menu_rounded),
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              )
            : null,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _nsBorder(context)),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                appBarTitle,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            if (isWideScreen) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: _nsEmeraldSoft(context),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  appBarPill,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: _nsEmeraldText(context),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Help & Support',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: _openSupportTicketDialog,
          ),
          IconButton(
            tooltip: 'Post gig',
            icon: const Icon(Icons.work_outline_rounded),
            onPressed: () => _openPostGigDialog(service),
          ),
          IconButton(
            tooltip: 'Publish marketplace brief',
            icon: const Icon(Icons.add_moderator_outlined),
            onPressed: () => _openCreateContractDialog(service),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 900;
          if (!isDesktop) {
            return _buildMobileBody(
              context,
              service,
              metrics,
              visibleGigs,
              visibleContracts,
              q,
              isAdmin,
              authUser,
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSidebarPanel(context, service, isAdmin),
              Expanded(
                child: _buildDesktopStage(
                  context,
                  service,
                  metrics,
                  visibleGigs,
                  visibleContracts,
                  q,
                  authUser,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const active = Color(0xFF0F9D68);
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? active : AppColors.card(context),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? active : AppColors.cardBorder(context),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textMain(context),
          ),
        ),
      ),
    );
  }
}
