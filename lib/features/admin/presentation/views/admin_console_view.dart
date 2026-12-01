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
  int _section = 0; // 0: Overview & Complaints, 1: Member Directory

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
                iconColor: const Color(0xFF059669),
                actionLabel: 'Synced',
                onTap: () {},
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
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
            ],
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
          ] else ...[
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
          ],
        ],
      ),
    );
  }
}
