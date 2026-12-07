import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/pastel_bento_widgets.dart';
import '../../../admin/data/services/admin_service.dart';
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
  });

  final dynamic user;
  final bool? isAdminCapable;

  @override
  ConsumerState<CampusFreelanceScreen> createState() =>
      _CampusFreelanceScreenState();
}

class _CampusFreelanceScreenState extends ConsumerState<CampusFreelanceScreen>
    with WidgetsBindingObserver {
  Timer? _autoRefreshTimer;
  int _walletSubTab = 0;

  static bool _isTestBinding() =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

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
  static const _nsEmerald = Color(0xFF14A800);
  static const _nsEmeraldDeep = Color(0xFF0F6E00);

  Color _nsCanvas(BuildContext ctx) =>
      AppColors.isDark(ctx) ? const Color(0xFF090E1A) : const Color(0xFFF6F7FA);

  Color _nsCard(BuildContext ctx) =>
      AppColors.isDark(ctx) ? const Color(0xFF111827) : Colors.white;

  Color _nsBorder(BuildContext ctx) =>
      AppColors.isDark(ctx)
          ? Colors.white.withValues(alpha: 0.10)
          : const Color(0xFFE4E4E7);

  Color _nsEmeraldSoft(BuildContext ctx) =>
      AppColors.isDark(ctx) ? const Color(0xFF122C16) : const Color(0xFFEDF8EB);

  Color _nsChipBg(BuildContext ctx) =>
      AppColors.isDark(ctx) ? const Color(0xFF1E293B) : const Color(0xFFF4F4F5);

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

  final TextEditingController _searchController = TextEditingController();
  int _activeTab = 0; // 0: Gigs, 1: Vaults, 2: Marketplace, 3: Wallet, 4: Client, 5: Talent, 6: Agency, 7: Insights, 8: Admin
  String _selectedCategory = 'All';
  String? _selectedContractId;
  bool _savedJobsOnly = false;

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Post Campus Gig',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Gig title',
                    hintText: 'e.g. Video Edit, Poster Design, or Flutter App',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  isExpanded: true,
                  items: [
                    ..._categories
                        .where((c) => c != 'All')
                        .map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis))),
                    const DropdownMenuItem(
                      value: '__CUSTOM__',
                      child: Text('Other (Enter custom work type)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                  decoration: const InputDecoration(labelText: 'Category (any work type)'),
                ),
                if (category == '__CUSTOM__') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: customCatCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Custom work category',
                      hintText: 'e.g. Photography, Accounting, CAD Drafting',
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
                    hintText: 'Stack, milestone timeline, and acceptance checks...',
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
                        setState(() => _activeTab = 0);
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
    String category = _categories.contains(prefillCategory) && prefillCategory != 'All'
        ? prefillCategory!
        : 'Fullstack';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Publish Marketplace Brief',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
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
                        .map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis))),
                    const DropdownMenuItem(
                      value: '__CUSTOM__',
                      child: Text('Other (Enter custom work type)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                  decoration: const InputDecoration(labelText: 'Category (any work type)'),
                ),
                if (category == '__CUSTOM__') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: customCatCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Custom work category',
                      hintText: 'e.g. Voiceover, Legal Review, Interior 3D',
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: budgetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Escrow budget (₹)'),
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
                if (err != null) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(err)),
                    );
                  }
                } else if (mounted) {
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Apply: ${job.title}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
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
                decoration: const InputDecoration(labelText: 'Delivery timeline (days)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: letterCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Cover pitch (min 20 chars)',
                ),
              ),
            ],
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
          backgroundColor: AppColors.card(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            'Bid on ${gig.title}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: bidCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Bid Amount (₹)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: daysCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Delivery Days'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: coverCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Cover Letter / Approach',
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!,
                      style:
                          const TextStyle(color: AppColors.error, fontSize: 12)),
                ],
              ],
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
                        bidAmount: int.tryParse(bidCtrl.text.trim()) ?? gig.budget,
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

  void _openContractDetailSheet(String contractId) {
    openContractRoomSheet(context, contractId);
  }

  Future<void> _openSupportTicketDialog() async {
    final subjectCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var category = 'GENERAL';
    var priority = 'MEDIUM';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Help & Support Ticket'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: subjectCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Subject',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Describe issue (min 10 chars)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Category',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'GENERAL', child: Text('General')),
                          DropdownMenuItem(value: 'ESCROW', child: Text('Escrow & Payouts')),
                          DropdownMenuItem(value: 'CONTRACT', child: Text('Contract Dispute')),
                          DropdownMenuItem(value: 'ACCOUNT', child: Text('Account & KYC')),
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
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Priority',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'LOW', child: Text('LOW')),
                          DropdownMenuItem(value: 'MEDIUM', child: Text('MEDIUM')),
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
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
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
                    content: Text(err ?? 'Support ticket submitted to Platform Control.'),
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

  Future<void> _switchWorkspaceMode(FreelanceService service, String mode) async {
    if (mode == 'AGENCY' && service.organizations.isEmpty) {
      setState(() => _activeTab = 6);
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
    final err = await service.switchWorkspaceMode(mode);
    if (!WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      try {
        await ref.read(authControllerProvider.notifier).switchWorkspaceMode(mode);
      } catch (_) {}
    }
    if (!mounted) return;
    if (err != null) {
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      );
      return;
    }
    setState(() {
      switch (mode) {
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
          if (_activeTab >= 4) {
            _activeTab = 0;
          }
          break;
      }
    });
  }

  List<_NavTabSpec> _buildNavTabs({
    required FreelanceService service,
    required int gigsCount,
    required int contractsCount,
    required bool isAdmin,
  }) {
    return [
      _NavTabSpec(0, 'Open Gigs ($gigsCount)', Icons.bolt_rounded),
      _NavTabSpec(1, 'Escrow Vaults ($contractsCount)', Icons.shield_outlined),
      _NavTabSpec(
        2,
        'Marketplace (${service.marketplaceJobs.length})',
        Icons.public_rounded,
      ),
      const _NavTabSpec(3, 'Wallet', Icons.account_balance_wallet_outlined),
      _NavTabSpec(
        4,
        'Client Desk (${service.myJobs.length})',
        Icons.assignment_ind_outlined,
      ),
      _NavTabSpec(
        5,
        'Talent (${service.publicTalent.length})',
        Icons.people_alt_outlined,
      ),
      _NavTabSpec(
        6,
        'Agency (${service.organizations.length})',
        Icons.apartment_rounded,
      ),
      const _NavTabSpec(7, 'Insights & Profile', Icons.analytics_outlined),
      const _NavTabSpec(9, 'Services & AI', Icons.storefront_outlined),
      if (isAdmin)
        const _NavTabSpec(8, 'Admin', Icons.admin_panel_settings_outlined),
    ];
  }

  Widget _buildHeroBanner(
    BuildContext context,
    FreelanceService service,
    FreelanceMetrics metrics,
  ) {
    final isDark = AppColors.isDark(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _nsCard(context),
        borderRadius: BorderRadius.circular(20),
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
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _nsEmeraldSoft(context),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Milestone Escrow · 10% Platform Fee',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _nsEmeraldDeep,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _nsEmeraldDeep,
                  side: const BorderSide(color: _nsEmerald),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => setState(() => _activeTab = 9),
                icon: const Icon(Icons.storefront_outlined, size: 15),
                label: const Text(
                  'Services & AI',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Turn campus & global skills into verified escrow payouts',
            style: TextStyle(
              color: AppColors.textMain(context),
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 8),
          WaveSparkline(
            values: [
              metrics.totalEscrowVolume > 0
                  ? metrics.totalEscrowVolume.toDouble()
                  : 1.0,
              metrics.releasedVolume > 0
                  ? metrics.releasedVolume.toDouble()
                  : 1.0,
              (metrics.openGigsCount * 500 + 1).toDouble(),
              (service.marketplaceJobs.length * 500 + 1).toDouble(),
            ],
            lineColor: _nsEmerald,
            height: 36,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _HeroStat(
                  label: 'Escrow Pool',
                  value: '₹${metrics.totalEscrowVolume}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroStat(
                  label: 'Released',
                  value: '₹${metrics.releasedVolume}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroStat(
                  label: 'Open Gigs',
                  value: '${metrics.openGigsCount}',
                ),
              ),
            ],
          ),
        ],
      ),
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
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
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
          color: contract.isSettled ? _nsEmeraldSoft(context) : _nsCard(context),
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
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(err)),
                          );
                        }
                      },
                      icon: Icon(
                        isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: isSaved ? _nsEmerald : AppColors.textMuted(context),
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
                            (ref.watch(authControllerProvider).valueOrNull?.id ?? '');
                        final isOwnJob =
                            currentUserId.isNotEmpty && job.clientId == currentUserId;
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
    if (mode != 'CLIENT' &&
        freelancerId != null &&
        freelancerId.isNotEmpty) {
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
    final totalNetMinor =
        totalGrossMinor > totalFeeMinor ? totalGrossMinor - totalFeeMinor : 0;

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
              Text('Available Balance: ₹${service.financeSummary.availableRupees}'),
              Text('Withdrawn Total: ₹${service.financeSummary.withdrawnRupees}'),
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
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (scopedPayments.isEmpty)
              Text(
                'Milestone escrow payments & captures will appear here.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted(context)),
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
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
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
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (scopedInvoices.isEmpty)
              Text(
                'Invoices auto-generate whenever escrow milestones settle.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted(context)),
              )
            else
              ...scopedInvoices.map((inv) {
                final numStr = (inv['invoiceNumber'] ?? inv['id'] ?? 'INV').toString();
                final totalMinor = (inv['totalMinor'] as num?)?.toInt() ??
                    (inv['totalAmountMinor'] as num?)?.toInt() ??
                    (inv['amountMinor'] as num?)?.toInt() ??
                    0;
                final feeMinor = (inv['platformFeeMinor'] as num?)?.toInt() ?? 0;
                final taxMinor = (inv['taxMinor'] as num?)?.toInt() ??
                    (inv['taxAmountMinor'] as num?)?.toInt() ??
                    0;
                final netMinor = totalMinor > feeMinor ? totalMinor - feeMinor : 0;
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
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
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
        return const [NorthstarWorkflowV2Panel()];
      default:
        return const [];
    }
  }

  Widget _buildDesktopSidebar(
    BuildContext context,
    FreelanceService service,
    List<_NavTabSpec> navTabs,
    bool isAdmin,
  ) {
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

    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: card,
        border: Border(right: BorderSide(color: border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _nsCanvas(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: activeBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.hub_outlined,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Northstar Workflow',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: textMain,
                              ),
                            ),
                            Container(
                              margin: const EdgeInsets.only(top: 2),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: activeSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${service.activeWorkspaceMode} WORKSPACE',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: _nsEmeraldDeep,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'WORKSPACE MODE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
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
                  childAspectRatio: 2.35,
                  children: modeSpecs.map((spec) {
                    final selected = service.activeWorkspaceMode == spec.$1;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _switchWorkspaceMode(service, spec.$1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: selected ? activeBg : AppColors.bg(context),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: selected ? activeBg : border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              spec.$3,
                              size: 14,
                              color: selected ? Colors.white : textMain,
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
                const SizedBox(height: 16),
                Text(
                  'MARKETPLACE & WORKSPACE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                ...navTabs.map((tab) {
                  final selected = _activeTab == tab.index;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _activeTab = tab.index),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? activeSoft : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              tab.icon,
                              size: 17,
                              color: selected ? _nsEmeraldDeep : textMuted,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                tab.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: selected ? _nsEmeraldDeep : textMain,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: activeBg,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _openCreateContractDialog(service),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                  label: const Text('Publish Brief'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _nsEmeraldDeep,
                    side: BorderSide(color: border),
                  ),
                  onPressed: () => _openPostGigDialog(service),
                  icon: const Icon(Icons.bolt_rounded, size: 17),
                  label: const Text('Post Campus Gig'),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: BoxDecoration(
              color: card,
              border: Border(top: BorderSide(color: border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textMain,
                    side: BorderSide(color: border),
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: _openSupportTicketDialog,
                  icon: const Icon(Icons.help_outline_rounded, size: 16),
                  label: const Text('Help & Support'),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textMain,
                    side: BorderSide(color: border),
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      setState(() => _activeTab = 0);
                    }
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text('← Dashboard'),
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
      final selectedContract = visibleContracts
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
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
        children: [
          if (_activeTab == 0 || _activeTab == 2 || _activeTab == 3) ...[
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
    );
  }

  Widget _buildMobileModeSwitcher(FreelanceService service, bool isAdmin) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in [
            ('FREELANCER', 'Freelancer'),
            ('CLIENT', 'Client'),
            ('AGENCY', 'Agency'),
            if (isAdmin) ('ADMIN', 'Admin'),
          ]) ...[
            ChoiceChip(
              label: Text(entry.$2),
              selected: service.activeWorkspaceMode == entry.$1,
              onSelected: (_) => _switchWorkspaceMode(service, entry.$1),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildMobileTabStrip(List<_NavTabSpec> navTabs) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final tab in navTabs) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 100),
              child: _ModeTab(
                label: tab.label,
                selected: _activeTab == tab.index,
                onTap: () => setState(() => _activeTab = tab.index),
              ),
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
    List<_NavTabSpec> navTabs,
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
                _buildMobileTabStrip(navTabs),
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
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (_activeTab == 0 || _activeTab == 3) ...[
            _buildHeroBanner(context, service, metrics),
            const SizedBox(height: 14),
          ],
          if (_activeTab == 0 || _activeTab == 1 || _activeTab == 2) ...[
            _buildSearchField(context),
            const SizedBox(height: 10),
          ],
          _buildMobileModeSwitcher(service, isAdmin),
          const SizedBox(height: 10),
          _buildMobileTabStrip(navTabs),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(freelanceServiceProvider);
    final isTestEnv =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final authUser =
        widget.user ?? (isTestEnv ? null : ref.watch(authControllerProvider).valueOrNull);
    final isAdmin = (widget.isAdminCapable == true) ||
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

    final navTabs = _buildNavTabs(
      service: service,
      gigsCount: visibleGigs.length,
      contractsCount: visibleContracts.length,
      isAdmin: isAdmin,
    );

    return Scaffold(
      backgroundColor: _nsCanvas(context),
      appBar: AppBar(
        backgroundColor: _nsCard(context),
        foregroundColor: AppColors.textMain(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _nsBorder(context)),
        ),
        title: Row(
          children: [
            const Flexible(
              child: Text(
                'Campus Freelance Hub',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: _nsEmeraldSoft(context),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'Jobs + Services',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: _nsEmeraldDeep,
                ),
              ),
            ),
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
              navTabs,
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
              _buildDesktopSidebar(context, service, navTabs, isAdmin),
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

class _NavTabSpec {
  final int index;
  final String label;
  final IconData icon;

  const _NavTabSpec(this.index, this.label, this.icon);
}

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;

  const _HeroStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFFF7F8FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : const Color(0xFFE4E4E7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: AppColors.textMuted(context), fontSize: 10.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: AppColors.textMain(context),
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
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
    const active = Color(0xFF14A800);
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
            color: selected ? active : const Color(0xFFE4E4E7),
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
