import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/pastel_bento_widgets.dart';
import '../../data/models/freelance_models.dart';
import '../../data/services/freelance_service.dart';

class CampusFreelanceScreen extends ConsumerStatefulWidget {
  const CampusFreelanceScreen({super.key});

  @override
  ConsumerState<CampusFreelanceScreen> createState() =>
      _CampusFreelanceScreenState();
}

class _CampusFreelanceScreenState extends ConsumerState<CampusFreelanceScreen> {
  static const _categories = [
    'All',
    'Fullstack',
    'UI/UX Design',
    'Mobile App',
    'Smart Contract',
    'Code Bounty',
  ];

  final TextEditingController _searchController = TextEditingController();
  int _activeTab = 0; // 0: Open Gigs, 1: Escrow Vaults
  String _selectedCategory = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openPostGigDialog(FreelanceService service) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final budgetCtrl = TextEditingController(text: '3500');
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
                    hintText: 'e.g. Hostel Mess Feedback App',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  items: _categories
                      .where((c) => c != 'All')
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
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
                      final error = await service.postGig(
                        title: titleCtrl.text,
                        description: descCtrl.text,
                        budget: budget,
                        category: category,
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
                  items: _categories
                      .where((c) => c != 'All')
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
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
                final budget = int.tryParse(budgetCtrl.text.trim()) ?? 6000;
                final err = await service.publishMarketplaceJob(
                  title: titleText,
                  description: descText,
                  category: category,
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

  Future<void> _openSubmitDeliverableDialog(
    FreelanceService service,
    String milestoneId,
  ) async {
    final notesCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Submit Deliverable',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: notesCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Deliverable summary or repository link (min 5 chars)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final notes = notesCtrl.text.trim();
              if (notes.length < 5) return;
              final err = await service.submitMilestoneDeliverable(milestoneId, notes);
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(err ?? 'Deliverable submitted for review.')),
                );
              }
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    notesCtrl.dispose();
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
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final service = ref.watch(freelanceServiceProvider);
          final contract =
              service.contracts.where((c) => c.id == contractId).firstOrNull;
          if (contract == null) return const SizedBox.shrink();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          contract.category,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '₹${contract.totalAmount}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    contract.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    contract.description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Milestones (${contract.completedMilestones}/${contract.milestones.length})',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...contract.milestones.map((ms) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            ms.isCompleted
                                ? Icons.check_circle_rounded
                                : Icons.schedule_rounded,
                            color: ms.isCompleted
                                ? AppColors.success
                                : AppColors.warning,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ms.title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    decoration: ms.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                                Text(
                                  '₹${ms.amount} · ${ms.status}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (ms.isCompleted)
                            const Text(
                              'Paid Out',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.success,
                              ),
                            )
                          else if (ms.status == 'CREATED' ||
                              ms.status == 'FUNDING_PENDING')
                            FilledButton.tonal(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                final err = await service.fundMilestoneSandbox(
                                  ms.id,
                                  'RAZORPAY_ROUTE',
                                );
                                if (!mounted) return;
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      err ?? 'Sandbox escrow funded cleanly.',
                                    ),
                                  ),
                                );
                              },
                              child: const Text('Fund'),
                            )
                          else if (ms.status == 'FUNDED' ||
                              ms.status == 'IN_PROGRESS' ||
                              ms.status == 'REVISION_REQUESTED')
                            FilledButton.tonal(
                              onPressed: () => _openSubmitDeliverableDialog(service, ms.id),
                              child: const Text('Submit'),
                            )
                          else if (ms.status == 'SUBMITTED' ||
                              ms.status == 'UNDER_REVIEW')
                            FilledButton.tonal(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                final err = await service.reviewMilestoneDeliverable(
                                  ms.id,
                                  'APPROVE',
                                );
                                if (!mounted) return;
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      err ?? 'Deliverable approved for release.',
                                    ),
                                  ),
                                );
                              },
                              child: const Text('Approve'),
                            )
                          else
                            FilledButton.tonal(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                final err = await service.releaseMilestonePayout(ms.id);
                                if (!mounted) return;
                                if (err != null) {
                                  await service.releaseDbEscrow(contract.id);
                                } else {
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text('Milestone escrow released cleanly.'),
                                    ),
                                  );
                                }
                              },
                              child: const Text('Release'),
                            ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(freelanceServiceProvider);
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

    final visibleContracts = service.contracts.where((c) {
      if (_selectedCategory != 'All' && c.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return c.title.toLowerCase().contains(q) ||
          c.clientName.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      appBar: AppBar(
        backgroundColor: AppColors.card(context),
        foregroundColor: AppColors.textMain(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Campus Freelance Hub',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Post gig',
            icon: const Icon(Icons.work_outline_rounded),
            onPressed: () => _openPostGigDialog(service),
          ),
          IconButton(
            tooltip: 'New escrow contract',
            icon: const Icon(Icons.add_moderator_outlined),
            onPressed: () => _openCreateContractDialog(service),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: service.fetchGigs,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            // Image 5 Pastel Bento Escrow Hero Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: AppColors.isDark(context)
                      ? const [Color(0xFF26234B), Color(0xFF3B202E)]
                      : const [Color(0xFFE5DEFF), Color(0xFFFAD7E5)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: AppColors.isDark(context) ? 0.25 : 0.05,
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.pastelHighlightInk(context),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Milestone Escrow · 10% Platform Fee',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Turn campus skills into verified escrow payouts',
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
                      metrics.totalEscrowVolume > 0 ? metrics.totalEscrowVolume.toDouble() : 1.0,
                      metrics.releasedVolume > 0 ? metrics.releasedVolume.toDouble() : 1.0,
                      (metrics.openGigsCount * 500 + 1).toDouble(),
                      (service.marketplaceJobs.length * 500 + 1).toDouble(),
                    ],
                    lineColor: const Color(0xFF4F46E5),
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
            ),

            const SizedBox(height: 14),

            // Search Bar
            TextField(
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
            ),

            const SizedBox(height: 12),

            // Workspace Mode Switcher + Segmented Tabs
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in const [
                    ('FREELANCER', 'Freelancer'),
                    ('CLIENT', 'Client'),
                    ('AGENCY', 'Agency'),
                  ]) ...[
                    ChoiceChip(
                      label: Text(entry.$2),
                      selected: service.activeWorkspaceMode == entry.$1,
                      onSelected: (_) async {
                        final err = await service.switchWorkspaceMode(entry.$1);
                        if (!context.mounted) return;
                        if (err != null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(err)),
                          );
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 10),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  SizedBox(
                    width: 140,
                    child: _ModeTab(
                      label: 'Open Gigs (${visibleGigs.length})',
                      selected: _activeTab == 0,
                      onTap: () => setState(() => _activeTab = 0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 150,
                    child: _ModeTab(
                      label: 'Escrow Vaults (${visibleContracts.length})',
                      selected: _activeTab == 1,
                      onTap: () => setState(() => _activeTab = 1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 136,
                    child: _ModeTab(
                      label: 'Marketplace (${service.marketplaceJobs.length})',
                      selected: _activeTab == 2,
                      onTap: () => setState(() => _activeTab = 2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 110,
                    child: _ModeTab(
                      label: 'Wallet',
                      selected: _activeTab == 3,
                      onTap: () => setState(() => _activeTab = 3),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // Category Filter Chips
            SizedBox(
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
            ),

            const SizedBox(height: 14),

            if (_activeTab == 0) ...[
              if (service.isLoadingGigs)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (visibleGigs.isEmpty)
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
                )
              else
                ...visibleGigs.map(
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
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.pastelMint(context),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                gig.category,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textMain(context),
                                ),
                              ),
                            ),
                            const Spacer(),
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
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textMuted(context),
                                ),
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () =>
                                  _openSubmitProposalDialog(service, gig),
                              child: const Text('Bid'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonal(
                              onPressed: () {
                                if (gig.proposals.isNotEmpty) {
                                  service
                                      .acceptProposal(
                                        gig.id,
                                        gig.proposals.first.id,
                                      )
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
                ),
            ] else if (_activeTab == 1) ...[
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
              ...visibleContracts.map((contract) {
                return GestureDetector(
                  onTap: () => _openContractDetailSheet(contract.id),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: contract.isSettled
                          ? AppColors.pastelMint(context)
                          : AppColors.card(context),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.cardBorder(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.pastelPeriwinkle(context),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                contract.category,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textMain(context),
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '₹${contract.totalAmount}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.success,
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
                          color: contract.isSettled
                              ? AppColors.success
                              : AppColors.accentIndigo,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              'Client: ${contract.clientName}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              contract.isSettled
                                  ? 'Settled (${contract.completedMilestones}/${contract.milestones.length})'
                                  : 'Escrow Locked (${contract.completedMilestones}/${contract.milestones.length})',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: contract.isSettled
                                    ? AppColors.success
                                    : AppColors.accentIndigo,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ] else if (_activeTab == 2) ...[
              if (service.marketplaceJobs.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.card(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.cardBorder(context)),
                  ),
                  child: const Text(
                    'No global or campus marketplace briefs loaded yet. Pull to refresh or publish a new brief.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ...service.marketplaceJobs.map(
                  (job) => Container(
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
                            Chip(label: Text('${job.visibilityScope} · ${job.category}')),
                            const Spacer(),
                            if (job.matchScore != null)
                              Text(
                                '${job.matchScore}% match',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.success,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          job.title,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          job.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: AppColors.textMuted(context)),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Budget: ₹${job.budgetMinRupees} – ₹${job.budgetMaxRupees} · ${job.proposalCount} proposals',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                              ),
                            ),
                            FilledButton.tonal(
                              onPressed: () => _openMarketplaceApplyDialog(service, job),
                              child: const Text('Apply'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ] else ...[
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
                      'Ledger Wallet & Payouts',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Text('Available Balance: ₹${service.financeSummary.availableRupees}'),
                    Text('Withdrawn Total: ₹${service.financeSummary.withdrawnRupees}'),
                    Text('Linked Payout Accounts: ${service.financeSummary.providerAccountCount}'),
                    Text('Invoices Generated: ${service.financeSummary.invoiceCount}'),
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
                              SnackBar(content: Text(err ?? 'Sandbox payout account linked.')),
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
                                    SnackBar(content: Text(err ?? 'Withdrawal submitted to ledger.')),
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
            ],
          ],
        ),
      ),
    );
  }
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
            ? Colors.white.withValues(alpha: 0.1)
            : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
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
    final active = AppColors.pastelHighlightInk(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? active : AppColors.card(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? active : AppColors.cardBorder(context),
          ),
        ),
        child: Text(
          label,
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
