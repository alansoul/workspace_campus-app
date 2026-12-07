import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/design_system/orbit_components.dart';
import 'package:campus_mobile/core/design_system/orbit_tokens.dart';
import 'package:campus_mobile/features/dashboard/presentation/controllers/shell_nav_provider.dart';
import 'package:campus_mobile/shared/widgets/interactive_spline_chart.dart';
import '../../../admin/presentation/views/admin_console_view.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/models/freelance_models.dart';
import '../../data/services/freelance_service.dart';
import '../widgets/northstar_contract_room_sheet.dart';
import '../widgets/northstar_role_panels.dart';
import '../widgets/workflow_v2_panels.dart';

class CampusFreelanceScreen extends ConsumerStatefulWidget {
  const CampusFreelanceScreen({
    super.key,
    this.user,
    this.isAdminCapable,
    this.embedded = false,
  });

  final dynamic user;
  final bool? isAdminCapable;
  final bool embedded;

  @override
  ConsumerState<CampusFreelanceScreen> createState() =>
      _CampusFreelanceScreenState();
}

class _CampusFreelanceScreenState extends ConsumerState<CampusFreelanceScreen>
    with WidgetsBindingObserver {
  Timer? _autoRefreshTimer;
  Timer? _searchDebounce;
  int _walletSubTab = 0;
  int _localTab = 2; // 0: Gigs, 1: Contracts, 2: Jobs, 3: Wallet, 4: Client, 5: Talent, 6: Agency, 7: Insights, 8: Admin, 9: Services & AI
  String _selectedCategory = 'All';
  String _searchQuery = '';
  String? _selectedContractId;
  bool _savedJobsOnly = false;

  final TextEditingController _searchController = TextEditingController();

  static bool _isTestBinding() =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!_isTestBinding()) {
      _autoRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (!mounted) return;
        ref.read(freelanceServiceProvider).refreshSilently();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isTestBinding() && mounted) {
      ref.read(freelanceServiceProvider).refreshSilently();
    }
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchDebounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  int _readActiveTab(WidgetRef ref) {
    if (widget.embedded) {
      return ref.watch(orbitFreelanceSectionProvider);
    }
    return _localTab;
  }

  void _setActiveTab(int tab) {
    if (widget.embedded) {
      ref.read(orbitFreelanceSectionProvider.notifier).state = tab;
    } else {
      setState(() => _localTab = tab);
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 140), () {
      if (!mounted) return;
      setState(() => _searchQuery = value.trim().toLowerCase());
    });
  }

  Future<void> _switchWorkspaceMode(FreelanceService service, String mode) async {
    final err = await service.switchWorkspaceMode(mode);
    if (!_isTestBinding()) {
      try {
        await ref.read(authControllerProvider.notifier).switchWorkspaceMode(mode);
      } catch (_) {}
    }
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    final nextTab = switch (mode) {
      'CLIENT' => 4,
      'AGENCY' => 6,
      'ADMIN' => 8,
      _ => 2,
    };
    _setActiveTab(nextTab);
  }

  void _openCategoryFilterSheet() {
    showOrbitAdaptiveModal<void>(
      context: context,
      desktopMaxWidth: 460,
      builder: (ctx) {
        final t = ctx.orbit;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            OrbitSpacing.md,
            OrbitSpacing.sm,
            OrbitSpacing.md,
            OrbitSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filter by Discipline',
                      style: OrbitTypography.sectionTitle(ctx),
                    ),
                  ),
                  if (_selectedCategory != 'All')
                    TextButton(
                      onPressed: () {
                        setState(() => _selectedCategory = 'All');
                        Navigator.pop(ctx);
                      },
                      child: const Text('Reset'),
                    ),
                ],
              ),
              const SizedBox(height: OrbitSpacing.sm),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _categories.length,
                  itemBuilder: (_, index) {
                    final cat = _categories[index];
                    final selected = _selectedCategory == cat;
                    return ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(OrbitRadius.md),
                      ),
                      selected: selected,
                      selectedTileColor: t.primarySoft,
                      title: Text(
                        cat,
                        style: TextStyle(
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected ? t.primary : t.textPrimary,
                        ),
                      ),
                      trailing: selected
                          ? Icon(Icons.check_rounded, color: t.primary, size: 18)
                          : null,
                      onTap: () {
                        setState(() => _selectedCategory = cat);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openWorkspaceRoleSheet(FreelanceService service, bool isAdmin) {
    final roles = [
      (
        mode: 'FREELANCER',
        title: 'Freelancer',
        subtitle: 'Find jobs, pitch briefs, sell service packages & withdraw funds.',
        icon: Icons.laptop_mac_rounded,
      ),
      (
        mode: 'CLIENT',
        title: 'Client',
        subtitle: 'Post project briefs, review talent proposals & release escrow.',
        icon: Icons.business_center_outlined,
      ),
      (
        mode: 'AGENCY',
        title: 'Agency Studio',
        subtitle: 'Manage team members, shared contracts & revenue splits.',
        icon: Icons.apartment_rounded,
      ),
      if (isAdmin)
        (
          mode: 'ADMIN',
          title: 'Marketplace Admin',
          subtitle: 'Resolve disputes, review KYC & reconcile escrow payouts.',
          icon: Icons.admin_panel_settings_outlined,
        ),
    ];

    showOrbitAdaptiveModal<void>(
      context: context,
      desktopMaxWidth: 440,
      builder: (ctx) {
        final t = ctx.orbit;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            OrbitSpacing.md,
            OrbitSpacing.sm,
            OrbitSpacing.md,
            OrbitSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Switch Workspace Role',
                style: OrbitTypography.sectionTitle(ctx),
              ),
              const SizedBox(height: 4),
              Text(
                'Scope marketplace tools and navigation to your active role.',
                style: OrbitTypography.secondary(ctx),
              ),
              const SizedBox(height: OrbitSpacing.md),
              ...roles.map((r) {
                final selected = service.activeWorkspaceMode == r.mode;
                return Padding(
                  padding: const EdgeInsets.only(bottom: OrbitSpacing.xs),
                  child: OrbitSurfaceCard(
                    selected: selected,
                    onTap: () {
                      Navigator.pop(ctx);
                      _switchWorkspaceMode(service, r.mode);
                    },
                    child: Row(
                      children: [
                        Icon(
                          r.icon,
                          size: 20,
                          color: selected ? t.primary : t.textSecondary,
                        ),
                        const SizedBox(width: OrbitSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.title,
                                style: OrbitTypography.cardTitle(ctx),
                              ),
                              Text(
                                r.subtitle,
                                style: OrbitTypography.meta(ctx),
                              ),
                            ],
                          ),
                        ),
                        if (selected)
                          Icon(Icons.check_circle_rounded,
                              size: 18, color: t.primary),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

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
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Post Campus Gig'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Gig title',
                      hintText: 'e.g. Video Edit, UI Audit, or Flutter Feature',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    isExpanded: true,
                    items: [
                      ..._categories
                          .where((c) => c != 'All')
                          .map((c) => DropdownMenuItem(
                              value: c,
                              child: Text(c, overflow: TextOverflow.ellipsis))),
                      const DropdownMenuItem(
                        value: '__CUSTOM__',
                        child: Text('Other (Enter custom work type)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => category = v);
                    },
                    decoration: const InputDecoration(labelText: 'Category'),
                  ),
                  if (category == '__CUSTOM__') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: customCatCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Custom category',
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: budgetCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Budget (₹)',
                      hintText: 'Minimum 50',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Deliverable scope',
                      hintText: 'Acceptance criteria & timeline...',
                    ),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      err!,
                      style: TextStyle(color: ctx.orbit.error, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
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
                        _setActiveTab(0);
                      } else {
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
    customCatCtrl.dispose();
  }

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
    String category =
        _categories.contains(prefillCategory) && prefillCategory != 'All'
            ? prefillCategory!
            : 'Fullstack';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Publish Project Brief'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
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
                          .map((c) => DropdownMenuItem(
                              value: c,
                              child: Text(c, overflow: TextOverflow.ellipsis))),
                      const DropdownMenuItem(
                        value: '__CUSTOM__',
                        child: Text('Other (Enter custom work type)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => category = v);
                    },
                    decoration: const InputDecoration(labelText: 'Category'),
                  ),
                  if (category == '__CUSTOM__') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: customCatCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Custom category',
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: budgetCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Budget (₹)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Deliverable summary (min 20 chars)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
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
                if (err != null && mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(err)));
                } else if (mounted) {
                  _setActiveTab(2);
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
    customCatCtrl.dispose();
  }

  Future<void> _openMarketplaceApplyDialog(
    FreelanceService service,
    MarketplaceJobModel job,
  ) async {
    final bidCtrl = TextEditingController(
      text: (job.budgetMaxRupees > 0 ? job.budgetMaxRupees : 5000).toString(),
    );
    final letterCtrl = TextEditingController();
    final daysCtrl = TextEditingController(text: '7');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Apply · ${job.title}', maxLines: 2, overflow: TextOverflow.ellipsis),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: bidCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Proposed bid (₹)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: daysCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Delivery timeline (days)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: letterCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Cover proposal (min 20 chars)',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final letter = letterCtrl.text.trim();
              if (letter.length < 20) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Cover pitch must be at least 20 characters.'),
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
                  SnackBar(content: Text(err ?? 'Proposal submitted.')),
                );
              }
            },
            child: const Text('Submit Proposal'),
          ),
        ],
      ),
    );
    bidCtrl.dispose();
    letterCtrl.dispose();
    daysCtrl.dispose();
  }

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
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Bid · ${gig.title}', maxLines: 2, overflow: TextOverflow.ellipsis),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: bidCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Bid Amount (₹)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: daysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Delivery Days'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: coverCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Cover Letter / Approach',
                    ),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      err!,
                      style: TextStyle(color: ctx.orbit.error, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (coverCtrl.text.trim().isEmpty) {
                        setDialogState(
                            () => err = 'Enter a short proposal note.');
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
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

  List<_RoleTabItem> _scopedTabsForRole(
    FreelanceService service,
    int gigsCount,
    int contractsCount,
    bool isAdmin,
  ) {
    final mode = service.activeWorkspaceMode;
    if (mode == 'CLIENT') {
      return [
        _RoleTabItem(4, 'Client Desk', Icons.business_center_outlined),
        _RoleTabItem(5, 'Find Talent', Icons.people_alt_outlined),
        const _RoleTabItem(9, 'Services & AI', Icons.storefront_outlined),
        _RoleTabItem(1, 'Contracts ($contractsCount)', Icons.shield_outlined),
        const _RoleTabItem(3, 'Billing', Icons.account_balance_wallet_outlined),
        _RoleTabItem(2, 'All Jobs', Icons.public_rounded),
        if (isAdmin)
          const _RoleTabItem(8, 'Admin', Icons.admin_panel_settings_outlined),
      ];
    }
    if (mode == 'AGENCY') {
      return [
        const _RoleTabItem(6, 'Agency Studio', Icons.apartment_rounded),
        _RoleTabItem(1, 'Contracts ($contractsCount)', Icons.shield_outlined),
        const _RoleTabItem(7, 'Analytics', Icons.analytics_outlined),
        const _RoleTabItem(3, 'Wallet', Icons.account_balance_wallet_outlined),
        _RoleTabItem(5, 'Talent', Icons.people_alt_outlined),
        _RoleTabItem(2, 'Jobs', Icons.public_rounded),
        if (isAdmin)
          const _RoleTabItem(8, 'Admin', Icons.admin_panel_settings_outlined),
      ];
    }
    if (mode == 'ADMIN' && isAdmin) {
      return [
        const _RoleTabItem(8, 'Admin Console', Icons.admin_panel_settings_outlined),
        _RoleTabItem(1, 'All Contracts ($contractsCount)', Icons.shield_outlined),
        _RoleTabItem(2, 'Marketplace', Icons.public_rounded),
        const _RoleTabItem(3, 'Treasury', Icons.account_balance_wallet_outlined),
      ];
    }
    return [
      _RoleTabItem(2, 'Find Jobs', Icons.public_rounded),
      const _RoleTabItem(9, 'Services & AI', Icons.storefront_outlined),
      _RoleTabItem(0, 'Open Gigs ($gigsCount)', Icons.bolt_rounded),
      _RoleTabItem(1, 'Contracts ($contractsCount)', Icons.shield_outlined),
      const _RoleTabItem(3, 'Wallet', Icons.account_balance_wallet_outlined),
      const _RoleTabItem(7, 'Profile & Stats', Icons.analytics_outlined),
      _RoleTabItem(5, 'Talent', Icons.people_alt_outlined),
      if (isAdmin)
        const _RoleTabItem(8, 'Admin', Icons.admin_panel_settings_outlined),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    final service = ref.watch(freelanceServiceProvider);
    final isTestEnv = _isTestBinding();
    final authUser = widget.user ??
        (isTestEnv ? null : ref.watch(authControllerProvider).valueOrNull);
    final isAdmin = (widget.isAdminCapable == true) ||
        (authUser?.isAdminCapable == true) ||
        service.activeWorkspaceMode == 'ADMIN';
    final activeTab = _readActiveTab(ref);

    final metrics = computeFreelanceMetrics(service.contracts, service.gigs);
    final q = _searchQuery;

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

    final roleTabs = _scopedTabsForRole(
      service,
      visibleGigs.length,
      visibleContracts.length,
      isAdmin,
    );

    final Widget content = LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= OrbitBreakpoints.desktopMin;

        if (isDesktop && !widget.embedded) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StandaloneFreelanceSidebar(
                service: service,
                tabs: roleTabs,
                activeTab: activeTab,
                isAdmin: isAdmin,
                onSelectTab: _setActiveTab,
                onSwitchMode: (m) => _switchWorkspaceMode(service, m),
                onPostBrief: () => _openCreateContractDialog(service),
                onPostGig: () => _openPostGigDialog(service),
              ),
              Expanded(
                child: _buildStage(
                  context: context,
                  t: t,
                  service: service,
                  metrics: metrics,
                  roleTabs: roleTabs,
                  visibleGigs: visibleGigs,
                  visibleContracts: visibleContracts,
                  activeTab: activeTab,
                  q: q,
                  isDesktop: true,
                  isAdmin: isAdmin,
                  authUser: authUser,
                ),
              ),
            ],
          );
        }

        return _buildStage(
          context: context,
          t: t,
          service: service,
          metrics: metrics,
          roleTabs: roleTabs,
          visibleGigs: visibleGigs,
          visibleContracts: visibleContracts,
          activeTab: activeTab,
          q: q,
          isDesktop: isDesktop,
          isAdmin: isAdmin,
          authUser: authUser,
        );
      },
    );

    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.surface,
        shape: Border(bottom: BorderSide(color: t.border)),
        title: const Text('Freelance'),
        actions: [
          IconButton(
            tooltip: 'Switch Role',
            icon: const Icon(Icons.swap_horiz_rounded),
            onPressed: () => _openWorkspaceRoleSheet(service, isAdmin),
          ),
          IconButton(
            tooltip: 'Post Gig',
            icon: const Icon(Icons.work_outline_rounded),
            onPressed: () => _openPostGigDialog(service),
          ),
          IconButton(
            tooltip: 'Publish Brief',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _openCreateContractDialog(service),
          ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildStage({
    required BuildContext context,
    required OrbitThemeTokens t,
    required FreelanceService service,
    required FreelanceMetrics metrics,
    required List<_RoleTabItem> roleTabs,
    required List<CampusGigModel> visibleGigs,
    required List<EscrowContractModel> visibleContracts,
    required int activeTab,
    required String q,
    required bool isDesktop,
    required bool isAdmin,
    required dynamic authUser,
  }) {
    if (activeTab == 8) {
      return AdminConsoleView(user: authUser);
    }

    if (isDesktop && activeTab == 1) {
      final selectedContract = visibleContracts
              .where((c) => c.id == _selectedContractId)
              .firstOrNull ??
          visibleContracts.firstOrNull;
      return Padding(
        padding: const EdgeInsets.all(OrbitSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSearchAndFilterToolbar(context, t, service, isDesktop, isAdmin),
            const SizedBox(height: OrbitSpacing.md),
            Expanded(
              child: visibleContracts.isEmpty
                  ? const OrbitEmptyState(
                      icon: Icons.shield_outlined,
                      title: 'No Active Contracts',
                      message:
                          'Accepted job proposals and escrow milestones automatically provision private contract rooms here.',
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 4,
                          child: ListView.builder(
                            itemCount: visibleContracts.length,
                            itemBuilder: (_, idx) {
                              final c = visibleContracts[idx];
                              return _buildContractCard(
                                context,
                                t,
                                c,
                                isSelected: selectedContract?.id == c.id,
                                onTap: () =>
                                    setState(() => _selectedContractId = c.id),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: OrbitSpacing.md),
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
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          isDesktop ? OrbitSpacing.xl : OrbitSpacing.md,
          isDesktop ? OrbitSpacing.lg : OrbitSpacing.md,
          isDesktop ? OrbitSpacing.xl : OrbitSpacing.md,
          OrbitSpacing.xxl,
        ),
        children: [
          _buildTopSummaryCard(
            context: context,
            t: t,
            service: service,
            metrics: metrics,
            isDesktop: isDesktop,
            isAdmin: isAdmin,
          ),
          if (!isDesktop) ...[
            const SizedBox(height: OrbitSpacing.sm),
            OrbitFilterBar(
              selectedKey: activeTab.toString(),
              onSelected: (k) => _setActiveTab(int.parse(k)),
              items: roleTabs
                  .map((r) => (
                        key: r.index.toString(),
                        label: r.label,
                        icon: r.icon,
                      ))
                  .toList(),
            ),
          ],
          if (activeTab == 0 || activeTab == 1 || activeTab == 2) ...[
            const SizedBox(height: OrbitSpacing.sm),
            _buildSearchAndFilterToolbar(context, t, service, isDesktop, isAdmin),
          ],
          const SizedBox(height: OrbitSpacing.md),
          if (activeTab == 0)
            _buildOpenGigsSection(context, t, service, visibleGigs, isDesktop)
          else if (activeTab == 1)
            _buildMobileContractsSection(context, t, visibleContracts)
          else if (activeTab == 2)
            _buildMarketplaceJobsSection(context, t, service, q, isDesktop)
          else if (activeTab == 3)
            _buildFinancialCentreSection(context, t, service, isDesktop)
          else if (activeTab == 4)
            NorthstarClientPanel(
              onPostJobPressed: () => _openCreateContractDialog(service),
              onContractCreated: () => _setActiveTab(1),
            )
          else if (activeTab == 5)
            const NorthstarTalentPanel()
          else if (activeTab == 6)
            const NorthstarAgencyPanel()
          else if (activeTab == 7)
            const NorthstarInsightsProfilePanel()
          else
            const NorthstarWorkflowV2Panel(),
        ],
      ),
    );
  }

  Widget _buildTopSummaryCard({
    required BuildContext context,
    required OrbitThemeTokens t,
    required FreelanceService service,
    required FreelanceMetrics metrics,
    required bool isDesktop,
    required bool isAdmin,
  }) {
    return OrbitSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: OrbitSpacing.xs,
              runSpacing: OrbitSpacing.xs,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(OrbitRadius.pill),
                  onTap: () => _openWorkspaceRoleSheet(service, isAdmin),
                  child: OrbitBadgePill(
                    label: 'Role: ${service.activeWorkspaceMode}',
                    icon: Icons.swap_horiz_rounded,
                    tone: OrbitSemanticTone.indigo,
                  ),
                ),
                if (isDesktop)
                  Wrap(
                    spacing: OrbitSpacing.xs,
                    runSpacing: OrbitSpacing.xs,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _openPostGigDialog(service),
                        icon: const Icon(Icons.bolt_rounded, size: 16),
                        label: const Text('Post Gig'),
                      ),
                      FilledButton.icon(
                        onPressed: () => _openCreateContractDialog(service),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Publish Brief'),
                      ),
                    ],
                  )
                else
                  TextButton.icon(
                    onPressed: () => _setActiveTab(9),
                    icon: const Icon(Icons.storefront_outlined, size: 16),
                    label: const Text('Services & AI'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: OrbitSpacing.sm),
          if (isDesktop)
            Row(
              children: [
                Expanded(
                  child: _SummaryStatBlock(
                    label: 'Available Balance',
                    value: '₹${service.financeSummary.availableRupees}',
                    valueSize: 24,
                  ),
                ),
                Expanded(
                  child: _SummaryStatBlock(
                    label: 'Escrow Pool',
                    value: '₹${metrics.totalEscrowVolume}',
                    valueSize: 18,
                  ),
                ),
                Expanded(
                  child: _SummaryStatBlock(
                    label: 'Released',
                    value: '₹${metrics.releasedVolume}',
                    valueSize: 18,
                    valueColor: t.success,
                  ),
                ),
              ],
            )
          else
            Wrap(
              spacing: OrbitSpacing.lg,
              runSpacing: OrbitSpacing.sm,
              children: [
                _SummaryStatBlock(
                  label: 'Available Balance',
                  value: '₹${service.financeSummary.availableRupees}',
                  valueSize: 22,
                ),
                _SummaryStatBlock(
                  label: 'Escrow Pool',
                  value: '₹${metrics.totalEscrowVolume}',
                  valueSize: 18,
                ),
                _SummaryStatBlock(
                  label: 'Released',
                  value: '₹${metrics.releasedVolume}',
                  valueSize: 18,
                  valueColor: t.success,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilterToolbar(
    BuildContext context,
    OrbitThemeTokens t,
    FreelanceService service,
    bool isDesktop,
    bool isAdmin,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  hintText: 'Search jobs, skills, contracts, or clients...',
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 17),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(width: OrbitSpacing.xs),
            OutlinedButton.icon(
              onPressed: _openCategoryFilterSheet,
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: Text(
                _selectedCategory == 'All' ? 'Filter' : _selectedCategory,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        if (isDesktop) ...[
          const SizedBox(height: OrbitSpacing.xs),
          OrbitFilterBar(
            selectedKey: _selectedCategory,
            onSelected: (k) => setState(() => _selectedCategory = k),
            items: _categories
                .take(8)
                .map((c) => (key: c, label: c, icon: null))
                .toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildContractCard(
    BuildContext context,
    OrbitThemeTokens t,
    EscrowContractModel contract, {
    bool isSelected = false,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: OrbitSpacing.sm),
      child: OrbitSurfaceCard(
        selected: isSelected,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OrbitBadgePill(
                      label: contract.category,
                      tone: OrbitSemanticTone.indigo,
                    ),
                  ),
                ),
                const SizedBox(width: OrbitSpacing.xs),
                Text(
                  '₹${contract.totalAmount}',
                  style: OrbitTypography.figure(
                    context,
                    size: 16,
                    color: contract.isSettled ? t.success : t.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: OrbitSpacing.xs),
            Text(contract.title, style: OrbitTypography.cardTitle(context)),
            const SizedBox(height: 3),
            Text(
              contract.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: OrbitTypography.secondary(context),
            ),
            const SizedBox(height: OrbitSpacing.sm),
            OrbitProgressBar(
              value: contract.progress,
              color: contract.isSettled ? t.success : t.primary,
            ),
            const SizedBox(height: OrbitSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Client: ${contract.clientName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OrbitTypography.meta(context),
                  ),
                ),
                OrbitBadgePill(
                  label: contract.isSettled
                      ? 'Settled (${contract.completedMilestones}/${contract.milestones.length})'
                      : 'Escrow (${contract.completedMilestones}/${contract.milestones.length})',
                  tone: contract.isSettled
                      ? OrbitSemanticTone.success
                      : OrbitSemanticTone.blue,
                  showDot: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileContractsSection(
    BuildContext context,
    OrbitThemeTokens t,
    List<EscrowContractModel> visibleContracts,
  ) {
    if (visibleContracts.isEmpty) {
      return const OrbitEmptyState(
        icon: Icons.shield_outlined,
        title: 'No Active Escrow Contracts',
        message:
            'Accepted job proposals automatically create milestone contracts and private chat channels.',
      );
    }
    return Column(
      children: visibleContracts
          .map(
            (c) => _buildContractCard(
              context,
              t,
              c,
              onTap: () => openContractRoomSheet(context, c.id),
            ),
          )
          .toList(),
    );
  }

  Widget _buildOpenGigsSection(
    BuildContext context,
    OrbitThemeTokens t,
    FreelanceService service,
    List<CampusGigModel> visibleGigs,
    bool isDesktop,
  ) {
    if (service.isLoadingGigs) return const OrbitLoadingState(lines: 3);
    if (visibleGigs.isEmpty) {
      return OrbitEmptyState(
        icon: Icons.work_outline_rounded,
        title: 'No Open Gigs',
        message: service.errorMessage ??
            'Post a quick campus gig or clear your active discipline filter.',
        actionLabel: 'Post Campus Gig',
        onAction: () => _openPostGigDialog(service),
      );
    }

    final cards = visibleGigs.map((gig) {
      return OrbitSurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                OrbitBadgePill(
                  label: gig.category,
                  tone: OrbitSemanticTone.indigo,
                ),
                const Spacer(),
                Text(
                  '₹${gig.budget}',
                  style: OrbitTypography.figure(context, size: 17),
                ),
              ],
            ),
            const SizedBox(height: OrbitSpacing.xs),
            Text(gig.title, style: OrbitTypography.cardTitle(context)),
            const SizedBox(height: 4),
            Text(
              gig.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: OrbitTypography.secondary(context),
            ),
            const SizedBox(height: OrbitSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: OrbitSpacing.xs,
                runSpacing: OrbitSpacing.xs,
                children: [
                  Text(
                    '${gig.clientName} · ${gig.proposalCount} bids',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OrbitTypography.meta(context),
                  ),
                  Wrap(
                    spacing: OrbitSpacing.xs,
                    children: [
                      OutlinedButton(
                        onPressed: () => _openSubmitProposalDialog(service, gig),
                        child: const Text('Bid'),
                      ),
                      FilledButton(
                        onPressed: () {
                          if (gig.proposals.isNotEmpty) {
                            service
                                .acceptProposal(gig.id, gig.proposals.first.id)
                                .then((err) {
                              if (!context.mounted) return;
                              if (err == null) {
                                _setActiveTab(1);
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
          ],
        ),
      );
    }).toList();

    if (isDesktop && cards.length > 1) {
      return LayoutBuilder(
        builder: (context, box) {
          final cols = box.maxWidth >= 820 ? 2 : 1;
          if (cols == 1) {
            return Column(
              children: cards
                  .map((c) => Padding(
                        padding: const EdgeInsets.only(bottom: OrbitSpacing.sm),
                        child: c,
                      ))
                  .toList(),
            );
          }
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cards.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: OrbitSpacing.sm,
              mainAxisSpacing: OrbitSpacing.sm,
              mainAxisExtent: 204,
            ),
            itemBuilder: (_, i) => cards[i],
          );
        },
      );
    }

    return Column(
      children: cards
          .map((c) => Padding(
                padding: const EdgeInsets.only(bottom: OrbitSpacing.sm),
                child: c,
              ))
          .toList(),
    );
  }

  Widget _buildMarketplaceJobsSection(
    BuildContext context,
    OrbitThemeTokens t,
    FreelanceService service,
    String q,
    bool isDesktop,
  ) {
    final visibleJobs = service.marketplaceJobs.where((job) {
      if (_savedJobsOnly && !service.savedJobIds.contains(job.id)) {
        return false;
      }
      if (_selectedCategory != 'All' &&
          !job.category
              .toLowerCase()
              .contains(_selectedCategory.toLowerCase())) {
        return false;
      }
      if (q.isEmpty) return true;
      return job.title.toLowerCase().contains(q) ||
          job.description.toLowerCase().contains(q) ||
          job.requiredSkills.any((s) => s.toLowerCase().contains(q));
    }).toList();

    final currentUserId =
        ref.watch(authControllerProvider).valueOrNull?.id ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: OrbitSpacing.xs,
          runSpacing: OrbitSpacing.xs,
          children: [
            FilterChip(
              selected: _savedJobsOnly,
              label: Text('Saved (${service.savedJobIds.length})'),
              avatar: const Icon(Icons.bookmark_outline_rounded, size: 15),
              onSelected: (v) => setState(() => _savedJobsOnly = v),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _openCreateContractDialog(service),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Publish Brief'),
            ),
          ],
        ),
        const SizedBox(height: OrbitSpacing.sm),
        if (visibleJobs.isEmpty)
          OrbitEmptyState(
            icon: Icons.public_rounded,
            title: 'No Matching Project Briefs',
            message:
                'Refresh or publish a new project brief to invite verified talent.',
            actionLabel: 'Publish Brief',
            onAction: () => _openCreateContractDialog(service),
          )
        else
          ...visibleJobs.map((job) {
            final isSaved = service.savedJobIds.contains(job.id);
            final isOwnJob =
                currentUserId.isNotEmpty && job.clientId == currentUserId;
            final alreadyApplied = service.myProposals.any(
              (p) =>
                  p.jobId == job.id &&
                  p.status != 'WITHDRAWN' &&
                  p.status != 'DECLINED' &&
                  p.status != 'EXPIRED',
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: OrbitSpacing.sm),
              child: OrbitSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: OrbitBadgePill(
                              label: '${job.visibilityScope} · ${job.category}',
                              tone: OrbitSemanticTone.indigo,
                            ),
                          ),
                        ),
                        if (job.matchScore != null) ...[
                          const SizedBox(width: 6),
                          OrbitBadgePill(
                            label: '${job.matchScore}% match',
                            tone: OrbitSemanticTone.success,
                          ),
                        ],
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
                            color: isSaved ? t.primary : t.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: OrbitSpacing.xs),
                    Text(job.title, style: OrbitTypography.cardTitle(context)),
                    const SizedBox(height: 4),
                    Text(
                      job.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: OrbitTypography.secondary(context),
                    ),
                    if (job.requiredSkills.isNotEmpty) ...[
                      const SizedBox(height: OrbitSpacing.xs),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: job.requiredSkills
                            .take(4)
                            .map((s) => OrbitBadgePill(label: s))
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: OrbitSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '₹${job.budgetMinRupees}–₹${job.budgetMaxRupees} · ${job.proposalCount} proposals',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: OrbitTypography.bodyMedium(context),
                          ),
                        ),
                        if (isOwnJob)
                          OutlinedButton(
                            onPressed: () => _setActiveTab(4),
                            child: const Text('Your Brief'),
                          )
                        else if (alreadyApplied)
                          const FilledButton.tonal(
                            onPressed: null,
                            child: Text('Proposal Sent'),
                          )
                        else
                          FilledButton(
                            onPressed: () =>
                                _openMarketplaceApplyDialog(service, job),
                            child: const Text('Apply'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildFinancialCentreSection(
    BuildContext context,
    OrbitThemeTokens t,
    FreelanceService service,
    bool isDesktop,
  ) {
    final earnedRupees = service.analytics.totalEarnedMinor ~/ 100;
    final spentRupees = service.analytics.totalSpentMinor ~/ 100;
    final totalGrossMinor = service.invoices.fold<int>(
      0,
      (sum, inv) =>
          sum +
          ((inv['totalMinor'] as num?)?.toInt() ??
              (inv['totalAmountMinor'] as num?)?.toInt() ??
              0),
    );
    final totalFeeMinor = service.invoices.fold<int>(
      0,
      (sum, inv) => sum + ((inv['platformFeeMinor'] as num?)?.toInt() ?? 0),
    );
    final totalNetMinor =
        totalGrossMinor > totalFeeMinor ? totalGrossMinor - totalFeeMinor : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OrbitSectionHeader(
          title: 'Financial Centre',
          subtitle: 'Verified escrow balances, invoices, and bank/UPI payouts.',
        ),
        const SizedBox(height: OrbitSpacing.sm),
        OrbitSegmentedTabs<int>(
          selectedValue: _walletSubTab,
          onChanged: (v) => setState(() => _walletSubTab = v),
          items: [
            const (value: 0, label: 'Earnings Split', icon: null),
            (
              value: 1,
              label: 'Ledger (${service.invoices.length})',
              icon: null,
            ),
            const (value: 2, label: 'Payouts', icon: null),
          ],
        ),
        const SizedBox(height: OrbitSpacing.md),
        if (_walletSubTab == 0)
          OrbitSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Earnings & 90/10 Commission Split',
                  style: OrbitTypography.cardTitle(context),
                ),
                const SizedBox(height: OrbitSpacing.sm),
                _LedgerRow('Gross Settled', '₹${totalGrossMinor ~/ 100}'),
                _LedgerRow('Platform Commission (10%)', '₹${totalFeeMinor ~/ 100}'),
                _LedgerRow('Net Settlement (90%)', '₹${totalNetMinor ~/ 100}',
                    valueColor: t.success),
                const Divider(height: 20),
                _LedgerRow(
                  'Available Balance',
                  '₹${service.financeSummary.availableRupees}',
                  valueColor: t.primary,
                ),
                _LedgerRow(
                  'Total Withdrawn',
                  '₹${service.financeSummary.withdrawnRupees}',
                ),
                if (earnedRupees > 0 || spentRupees > 0) ...[
                  const Divider(height: 20),
                  _LedgerRow('Lifetime Earned', '₹$earnedRupees'),
                  _LedgerRow('Client Spend', '₹$spentRupees'),
                ],
                const SizedBox(height: OrbitSpacing.sm),
                RepaintBoundary(
                  child: InteractiveSplineChart(
                    title: 'Settlement Trajectory',
                    subtitle: 'Gross, net settlement & withdrawable balance',
                    accentColor: t.primary,
                    height: 140,
                    points: [
                      SplineDataPoint(
                        label: 'Gross',
                        value: (totalGrossMinor / 100).clamp(0, double.infinity),
                        displayValue: '₹${totalGrossMinor ~/ 100}',
                      ),
                      SplineDataPoint(
                        label: 'Net 90%',
                        value: (totalNetMinor / 100).clamp(0, double.infinity),
                        displayValue: '₹${totalNetMinor ~/ 100}',
                      ),
                      SplineDataPoint(
                        label: 'Available',
                        value: service.financeSummary.availableRupees.toDouble(),
                        displayValue: '₹${service.financeSummary.availableRupees}',
                      ),
                      SplineDataPoint(
                        label: 'Withdrawn',
                        value: service.financeSummary.withdrawnRupees.toDouble(),
                        displayValue: '₹${service.financeSummary.withdrawnRupees}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else if (_walletSubTab == 2)
          OrbitSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Payout Accounts & Withdrawals',
                  style: OrbitTypography.cardTitle(context),
                ),
                const SizedBox(height: OrbitSpacing.sm),
                _LedgerRow(
                  'Available to Withdraw',
                  '₹${service.financeSummary.availableRupees}',
                  valueColor: t.primary,
                ),
                _LedgerRow(
                  'Withdrawn Total',
                  '₹${service.financeSummary.withdrawnRupees}',
                ),
                _LedgerRow(
                  'Linked Accounts',
                  '${service.financeSummary.providerAccountCount}',
                ),
                const SizedBox(height: OrbitSpacing.md),
                Wrap(
                  spacing: OrbitSpacing.xs,
                  runSpacing: OrbitSpacing.xs,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        final err = await service.registerSandboxPayoutAccount(
                          'acc_mobile_${DateTime.now().millisecondsSinceEpoch}',
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content:
                                Text(err ?? 'Sandbox payout account linked.'),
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
          )
        else ...[
          OrbitSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Payment Orders (${service.payments.length})',
                  style: OrbitTypography.cardTitle(context),
                ),
                const SizedBox(height: OrbitSpacing.xs),
                if (service.payments.isEmpty)
                  Text(
                    'Escrow milestone payments and captures appear here.',
                    style: OrbitTypography.secondary(context),
                  )
                else
                  ...service.payments.map((p) {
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
                              style: OrbitTypography.bodyMedium(context),
                            ),
                          ),
                          Text(
                            '₹${amountMinor ~/ 100}',
                            style: OrbitTypography.figure(
                              context,
                              size: 15,
                              color: t.success,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
          const SizedBox(height: OrbitSpacing.sm),
          OrbitSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GST Invoices (${service.invoices.length})',
                  style: OrbitTypography.cardTitle(context),
                ),
                const SizedBox(height: OrbitSpacing.xs),
                if (service.invoices.isEmpty)
                  Text(
                    'GST invoices generate automatically on milestone settlement.',
                    style: OrbitTypography.secondary(context),
                  )
                else
                  ...service.invoices.map((inv) {
                    final numStr =
                        (inv['invoiceNumber'] ?? inv['id'] ?? 'INV').toString();
                    final totalMinor = (inv['totalMinor'] as num?)?.toInt() ??
                        (inv['totalAmountMinor'] as num?)?.toInt() ??
                        (inv['amountMinor'] as num?)?.toInt() ??
                        0;
                    final feeMinor =
                        (inv['platformFeeMinor'] as num?)?.toInt() ?? 0;
                    final taxMinor = (inv['taxMinor'] as num?)?.toInt() ??
                        (inv['taxAmountMinor'] as num?)?.toInt() ??
                        0;
                    final netMinor =
                        totalMinor > feeMinor ? totalMinor - feeMinor : 0;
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
                              style: OrbitTypography.bodyMedium(context),
                            ),
                          ),
                          Text(
                            '₹${totalMinor ~/ 100}',
                            style: OrbitTypography.figure(context, size: 15),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _RoleTabItem {
  final int index;
  final String label;
  final IconData icon;
  const _RoleTabItem(this.index, this.label, this.icon);
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow(this.label, this.value, {this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: OrbitTypography.secondary(context)),
          ),
          Text(
            value,
            style: OrbitTypography.figure(context, size: 15, color: valueColor),
          ),
        ],
      ),
    );
  }
}

class _StandaloneFreelanceSidebar extends StatelessWidget {
  const _StandaloneFreelanceSidebar({
    required this.service,
    required this.tabs,
    required this.activeTab,
    required this.isAdmin,
    required this.onSelectTab,
    required this.onSwitchMode,
    required this.onPostBrief,
    required this.onPostGig,
  });

  final FreelanceService service;
  final List<_RoleTabItem> tabs;
  final int activeTab;
  final bool isAdmin;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<String> onSwitchMode;
  final VoidCallback onPostBrief;
  final VoidCallback onPostGig;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return Container(
      width: 248,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: t.border)),
      ),
      child: Material(
        color: t.surface,
        child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 20),
        children: [
          Row(
            children: [
              const OrbitLogoMark(size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Northstar Orbit',
                        style: OrbitTypography.cardTitle(context)),
                    Text('Freelance Hub', style: OrbitTypography.meta(context)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text('ROLE MODE', style: OrbitTypography.eyebrow(context)),
          const SizedBox(height: 6),
          OrbitSegmentedTabs<String>(
            selectedValue:
                service.activeWorkspaceMode == 'ADMIN' && !isAdmin
                    ? 'FREELANCER'
                    : service.activeWorkspaceMode,
            onChanged: onSwitchMode,
            items: const [
              (value: 'FREELANCER', label: 'Talent', icon: null),
              (value: 'CLIENT', label: 'Client', icon: null),
              (value: 'AGENCY', label: 'Agency', icon: null),
            ],
          ),
          const SizedBox(height: 16),
          Text('SECTIONS', style: OrbitTypography.eyebrow(context)),
          const SizedBox(height: 6),
          ...tabs.map((tab) {
            final selected = activeTab == tab.index;
            return Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                selected: selected,
                selectedTileColor: t.primarySoft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(OrbitRadius.sm),
                ),
                leading: Icon(
                  tab.icon,
                  size: 16,
                  color: selected ? t.primary : t.textSecondary,
                ),
                title: Text(
                  tab.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? t.primary : t.textPrimary,
                  ),
                ),
                onTap: () => onSelectTab(tab.index),
              ),
            );
          }),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onPostBrief,
            icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
            label: const Text('Publish Brief'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onPostGig,
            icon: const Icon(Icons.bolt_rounded, size: 17),
            label: const Text('Post Campus Gig'),
          ),
        ],
        ),
      ),
    );
  }
}

class _SummaryStatBlock extends StatelessWidget {
  const _SummaryStatBlock({
    required this.label,
    required this.value,
    required this.valueSize,
    this.valueColor,
  });

  final String label;
  final String value;
  final double valueSize;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: OrbitTypography.meta(context)),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: OrbitTypography.figure(
            context,
            size: valueSize,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
