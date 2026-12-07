import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/pastel_bento_widgets.dart';
import '../../../academics/data/services/academics_service.dart';
import '../../data/services/admin_service.dart';

class AdminConsoleView extends ConsumerStatefulWidget {
  const AdminConsoleView({super.key, this.user});
  final dynamic user;

  @override
  ConsumerState<AdminConsoleView> createState() => _AdminConsoleViewState();
}

class _AdminConsoleViewState extends ConsumerState<AdminConsoleView> {
  int _section = 0; // 0: Overview & Complaints, 1: Member Directory, 2: Marketplace & Escrow
  final _reconcileAmountCtrl = TextEditingController(text: '0');
  final _reconcileDateCtrl = TextEditingController(
    text: DateTime.now().toIso8601String().substring(0, 10),
  );
  final _disputeNoteCtrl = TextEditingController();
  String _reconcileProvider = 'RAZORPAY_ROUTE';

  @override
  void dispose() {
    _reconcileAmountCtrl.dispose();
    _reconcileDateCtrl.dispose();
    _disputeNoteCtrl.dispose();
    super.dispose();
  }

  void _notify(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(adminServiceProvider);
    final academics = ref.watch(academicsServiceProvider);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([admin.fetchOverview(), academics.fetchAll()]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 110),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.pastelPeriwinkle(context),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'INSTITUTIONAL GOVERNANCE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    color: textMain,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  admin.universityName,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: textMain,
                  ),
                ),
                const SizedBox(height: 10),
                if (admin.domains.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: admin.domains
                        .map(
                          (d) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '@$d',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.inkNavy,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 168,
            ),
            children: [
              PastelBentoTile(
                title: 'Students',
                metric: '${admin.totalStudents}',
                subtitle: 'Verified campus members',
                backgroundColor: AppColors.pastelSky(context),
                icon: Icons.people_alt_rounded,
                iconColor: const Color(0xFF0284C7),
                actionLabel: 'Directory',
                onTap: () => setState(() => _section = 1),
              ),
              PastelBentoTile(
                title: 'Open Tickets',
                metric: '${admin.pendingComplaints}',
                subtitle: 'Hostel, Mess & Academic desk',
                backgroundColor: AppColors.pastelBlush(context),
                icon: Icons.support_agent_rounded,
                iconColor: const Color(0xFFDB2777),
                actionLabel: 'Review',
                onTap: () => setState(() => _section = 0),
              ),
              PastelBentoTile(
                title: 'Notices & Events',
                metric: '${admin.totalNotices + admin.totalEvents}',
                subtitle: '${admin.totalNotices} notices · ${admin.totalEvents} events',
                backgroundColor: AppColors.pastelApricot(context),
                icon: Icons.campaign_rounded,
                iconColor: const Color(0xFFD97706),
                actionLabel: 'Active',
                onTap: () {},
              ),
              PastelBentoTile(
                title: 'Notes & Gigs',
                metric: '${admin.totalNotes + admin.totalGigs}',
                subtitle: '${admin.totalNotes} PDFs · ${admin.totalGigs} bounties',
                backgroundColor: AppColors.pastelMint(context),
                icon: Icons.folder_special_rounded,
                iconColor: const Color(0xFF238A69),
                actionLabel: 'Synced',
                onTap: () {},
              ),
            ],
          ),

          const SizedBox(height: 16),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('Complaints (${academics.complaints.length})'),
                  selected: _section == 0,
                  onSelected: (_) => setState(() => _section = 0),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text('Members (${admin.users.length})'),
                  selected: _section == 1,
                  onSelected: (_) => setState(() => _section = 1),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text('Marketplace & Escrow (${admin.adminDisputes.length})'),
                  selected: _section == 2,
                  onSelected: (_) => setState(() => _section = 2),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          if (admin.isLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_section == 0) ...[
            if (academics.complaints.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Text(
                  'No pending student grievances.',
                  style: TextStyle(color: textMuted),
                ),
              )
            else
              ...academics.complaints.map((c) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                c.title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: textMain,
                                ),
                              ),
                            ),
                            Text(
                              c.status,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: c.status == 'RESOLVED'
                                    ? AppColors.success
                                    : AppColors.warning,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${c.category} · ${c.authorName}',
                          style: TextStyle(fontSize: 11.5, color: textMuted),
                        ),
                        const SizedBox(height: 4),
                        Text(c.description,
                            style: TextStyle(fontSize: 12, color: textMain)),
                        if (c.status != 'RESOLVED') ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              OutlinedButton(
                                onPressed: () => academics.updateComplaintStatus(
                                    c.id, 'UNDER_REVIEW'),
                                child: const Text('Review'),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () => academics.updateComplaintStatus(
                                    c.id, 'RESOLVED'),
                                child: const Text('Resolve'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  )),
          ] else if (_section == 1) ...[
            ...admin.users.map((u) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.pastelPeriwinkle(context),
                        child: Text(
                          u.fullName.isNotEmpty
                              ? u.fullName[0].toUpperCase()
                              : 'U',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: textMain,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u.fullName,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: textMain,
                              ),
                            ),
                            Text(
                              '${u.email} · ${u.role}',
                              style:
                                  TextStyle(fontSize: 11.5, color: textMuted),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => admin.toggleUserStatus(u),
                        child: Text(
                          u.status == 'ACTIVE' ? 'Active' : 'Suspended',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: u.status == 'ACTIVE'
                                ? AppColors.success
                                : AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Northstar Marketplace Governance',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: textMain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text('Open Jobs: ${admin.marketplaceMetrics['openJobs'] ?? 0}'),
                      Text('Active Contracts: ${admin.marketplaceMetrics['activeContracts'] ?? 0}'),
                      Text('Open Disputes: ${admin.marketplaceMetrics['openDisputes'] ?? 0}'),
                      Text(
                        'Escrow Held: ₹${((admin.marketplaceMetrics['escrowLiabilityMinor'] as num?)?.toInt() ?? 0) ~/ 100}',
                      ),
                      Text(
                        'Fees Earned: ₹${((admin.marketplaceMetrics['platformFeeRevenueMinor'] as num?)?.toInt() ?? 0) ~/ 100}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pending KYC Queue (${admin.pendingKycProfiles.length + admin.pendingProviderAccounts.length})',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: textMain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (admin.pendingKycProfiles.isEmpty &&
                      admin.pendingProviderAccounts.isEmpty)
                    Text('No pending KYC requests.',
                        style: TextStyle(fontSize: 12, color: textMuted)),
                  ...admin.pendingKycProfiles.map((p) {
                    final u = (p['user'] as Map<String, dynamic>?) ?? const {};
                    final pid = p['id']?.toString() ?? '';
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(u['fullName']?.toString() ?? 'Freelancer KYC'),
                      subtitle: Text(u['email']?.toString() ?? ''),
                      trailing: Wrap(
                        spacing: 6,
                        children: [
                          FilledButton(
                            onPressed: () async {
                              final err = await admin.reviewKyc(
                                targetType: 'FREELANCER',
                                targetId: pid,
                                status: 'VERIFIED',
                              );
                              _notify(err ?? 'KYC Verified.');
                            },
                            child: const Text('Verify', style: TextStyle(fontSize: 11)),
                          ),
                          OutlinedButton(
                            onPressed: () async {
                              final err = await admin.reviewKyc(
                                targetType: 'FREELANCER',
                                targetId: pid,
                                status: 'REJECTED',
                              );
                              _notify(err ?? 'KYC Rejected.');
                            },
                            child: const Text('Reject', style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    );
                  }),
                  ...admin.pendingProviderAccounts.map((acc) {
                    final aid = acc['id']?.toString() ?? '';
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                          '${acc['provider']} · ****${acc['maskedBankLast4'] ?? '0000'}'),
                      trailing: FilledButton.tonal(
                        onPressed: () async {
                          final err = await admin.reviewKyc(
                            targetType: 'PROVIDER_ACCOUNT',
                            targetId: aid,
                            status: 'VERIFIED',
                          );
                          _notify(err ?? 'Payout account verified.');
                        },
                        child: const Text('Approve Bank', style: TextStyle(fontSize: 11)),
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
                color: card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Escrow Disputes (${admin.adminDisputes.length})',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: textMain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (admin.adminDisputes.isEmpty)
                    Text('No disputes filed.',
                        style: TextStyle(fontSize: 12, color: textMuted))
                  else ...[
                    TextField(
                      controller: _disputeNoteCtrl,
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Adjudication resolution note',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...admin.adminDisputes.map((d) {
                      final did = d['id']?.toString() ?? '';
                      final status = d['status']?.toString() ?? 'OPEN';
                      final active = status == 'OPEN' || status == 'UNDER_REVIEW';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${d['reason'] ?? 'Dispute'} · $status',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: textMain,
                              ),
                            ),
                            Text(
                              d['evidenceNotes']?.toString() ?? '',
                              style: TextStyle(fontSize: 12, color: textMuted),
                            ),
                            if (active) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [
                                  FilledButton(
                                    onPressed: () async {
                                      final note = _disputeNoteCtrl.text.trim();
                                      final err = await admin.resolveDispute(
                                        disputeId: did,
                                        decision: 'RELEASE_TO_FREELANCER',
                                        notes: note.length < 5
                                            ? 'Resolved via Mobile Admin Console'
                                            : note,
                                      );
                                      _notify(err ?? 'Released to freelancer.');
                                    },
                                    child: const Text('Release'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () async {
                                      final note = _disputeNoteCtrl.text.trim();
                                      final err = await admin.resolveDispute(
                                        disputeId: did,
                                        decision: 'REFUND_TO_CLIENT',
                                        notes: note.length < 5
                                            ? 'Refunded via Mobile Admin Console'
                                            : note,
                                      );
                                      _notify(err ?? 'Refunded to client.');
                                    },
                                    child: const Text('Refund'),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Daily Settlement Reconciliation & Moderation',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: textMain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      DropdownButton<String>(
                        value: _reconcileProvider,
                        items: const [
                          DropdownMenuItem(
                              value: 'RAZORPAY_ROUTE', child: Text('Razorpay')),
                          DropdownMenuItem(
                              value: 'CASHFREE_EASY_SPLIT', child: Text('Cashfree')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _reconcileProvider = v);
                        },
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _reconcileDateCtrl,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'YYYY-MM-DD',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _reconcileAmountCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Gateway ₹',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: () async {
                      final rupees =
                          int.tryParse(_reconcileAmountCtrl.text.trim()) ?? 0;
                      final err = await admin.reconcileSettlement(
                        provider: _reconcileProvider,
                        settlementDateIso: '${_reconcileDateCtrl.text.trim()}T00:00:00.000Z',
                        providerTotalMinor: rupees * 100,
                      );
                      _notify(err ?? 'Reconciliation recorded.');
                    },
                    child: const Text('Run Reconciliation'),
                  ),
                  if (admin.recentJobs.isNotEmpty) ...[
                    const Divider(height: 20),
                    ...admin.recentJobs.take(4).map((j) {
                      final isMod = j['isModerated'] == true;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(j['title']?.toString() ?? 'Job'),
                        subtitle: Text(
                            '${j['status']} · ${isMod ? 'Moderated' : 'Live'}'),
                        trailing: TextButton(
                          onPressed: () async {
                            final err = await admin.moderateEntity(
                              entityType: 'JOB',
                              entityId: j['id']?.toString() ?? '',
                              currentlyModerated: isMod,
                            );
                            _notify(err ?? 'Moderation updated.');
                          },
                          child: Text(isMod ? 'Restore' : 'Moderate'),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
