import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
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
    String? prefillClient,
    String? prefillCategory,
    String? prefillDesc,
    int? prefillBudget,
  }) async {
    final titleCtrl = TextEditingController(text: prefillTitle ?? '');
    final clientCtrl = TextEditingController(text: prefillClient ?? '');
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
            'New Escrow Agreement',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Agreement title'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: clientCtrl,
                  decoration: const InputDecoration(labelText: 'Client / Peer name'),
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
                  decoration: const InputDecoration(labelText: 'Escrow vault amount (₹)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Deliverable summary'),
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
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty ||
                    clientCtrl.text.trim().isEmpty) {
                  return;
                }
                service.createContract(
                  title: titleCtrl.text,
                  clientName: clientCtrl.text,
                  category: category,
                  description: descCtrl.text,
                  amount: int.tryParse(budgetCtrl.text.trim()) ?? 6000,
                );
                Navigator.of(ctx).pop();
                setState(() => _activeTab = 1);
              },
              child: const Text('Lock Vault'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    clientCtrl.dispose();
    descCtrl.dispose();
    budgetCtrl.dispose();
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
                                  '₹${ms.amount}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!ms.isCompleted)
                            FilledButton.tonal(
                              onPressed: () => service.releaseMilestone(
                                contract.id,
                                ms.id,
                              ),
                              child: const Text('Release'),
                            )
                          else
                            const Text(
                              'Paid Out',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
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
            // Bento Hero Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF064E3B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1E0F172A),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.verified_user_rounded, color: Color(0xFF34D399), size: 16),
                      SizedBox(width: 6),
                      Text(
                        '0% Take-Rate Escrow & Gigs',
                        style: TextStyle(
                          color: Color(0xFF6EE7B7),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Turn campus skills into verified escrow payouts',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 14),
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
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                hintText: 'Search campus gigs, contracts, or peers...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Segmented Tabs
            Row(
              children: [
                Expanded(
                  child: _ModeTab(
                    label: 'Open Gigs (${visibleGigs.length})',
                    selected: _activeTab == 0,
                    onTap: () => setState(() => _activeTab = 0),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeTab(
                    label: 'Escrow Vaults (${visibleContracts.length})',
                    selected: _activeTab == 1,
                    onTap: () => setState(() => _activeTab = 1),
                  ),
                ),
              ],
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
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.work_history_outlined,
                        size: 36,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        service.errorMessage ?? 'No open gigs match this filter yet.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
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
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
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
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                gig.category,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF047857),
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '₹${gig.budget}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          gig.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          gig.description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Text(
                              '${gig.clientName} • ${gig.proposalCount} bids',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const Spacer(),
                            FilledButton.tonal(
                              onPressed: () => _openCreateContractDialog(
                                service,
                                prefillTitle: gig.title,
                                prefillClient: gig.clientName,
                                prefillCategory: gig.category,
                                prefillDesc: gig.description,
                                prefillBudget: gig.budget,
                              ),
                              child: const Text('Start Escrow'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ] else ...[
              ...visibleContracts.map((contract) {
                return GestureDetector(
                  onTap: () => _openContractDetailSheet(contract.id),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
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
                                color: AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(10),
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
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          contract.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: contract.progress,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(8),
                          backgroundColor: AppColors.inputFill,
                          color: contract.isSettled
                              ? AppColors.success
                              : AppColors.accentIndigo,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              'Client: ${contract.clientName}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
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
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.secondary : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.secondary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
