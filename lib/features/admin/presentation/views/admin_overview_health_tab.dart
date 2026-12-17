// ============================================================================
// admin_overview_health_tab.dart
// Purpose: Displays platform KPI cards, financial liabilities vs. fee revenue,
//          pending operator action shortcuts, system health matrix, and recent
//          platform activity.
// Role in app: Default landing section (section 3) of `AdminConsoleView`;
//              reads telemetry from `AdminService` and jumps to other console
//              sections via `onJumpToSection`.
// ============================================================================

import 'package:flutter/material.dart';
import '../../data/services/admin_service.dart';
import 'admin_ui_kit.dart';

/// Default overview dashboard showing platform KPIs, financial summaries,
/// pending action shortcuts, and backend service health checks.
class AdminOverviewHealthTab extends StatelessWidget {
  /// Creates an `AdminOverviewHealthTab`.
  const AdminOverviewHealthTab({
    super.key,
    required this.admin,
    required this.onJumpToSection,
  });

  /// Shared admin service supplying overview, financial, and health telemetry.
  final AdminService admin;

  /// Callback invoked when tapping a KPI card or action chip to switch sections.
  final ValueChanged<int> onJumpToSection;

  /// Builds the responsive KPI grid, financial breakdown, health matrix, and feed.
  @override
  Widget build(BuildContext context) {
    final m = admin.controlMetrics;
    final fin = admin.controlFinancial;
    final pending = admin.controlPendingActions;
    final health = admin.systemHealth;
    final muted = AdminUiTokens.muted(context);
    final ink = AdminUiTokens.ink(context);

    // Normalize health checks whether the API returns a list or a dependency map.
    final checksRaw = health['checks'] ?? health['services'] ?? const [];
    final checks = checksRaw is List
        ? checksRaw.whereType<Map<String, dynamic>>().toList()
        : (health['dependencies'] is Map<String, dynamic>
            ? (health['dependencies'] as Map<String, dynamic>)
                .entries
                .map((e) => {
                      'name': e.key,
                      'status': e.value is Map
                          ? (e.value['status'] ?? 'UNKNOWN').toString()
                          : e.value.toString(),
                      'detail': e.value is Map
                          ? (e.value['latencyMs'] != null
                              ? '${e.value['latencyMs']} ms'
                              : (e.value['detail'] ?? '').toString())
                          : '',
                    })
                .toList()
            : <Map<String, dynamic>>[]);

    // Tuple schema: (label, primary value, subtitle hint, icon, highlight, targetSectionId).
    // Falls back to legacy overview/marketplace fields when Control Centre metrics are absent.
    final metricCards = [
      (
        'Total Users',
        '${m['totalUsers'] ?? admin.users.length}',
        '${m['activeUsers'] ?? 0} active',
        Icons.group_outlined,
        true,
        4,
      ),
      (
        'Verified Students',
        '${m['verifiedStudents'] ?? admin.totalStudents}',
        'Campus verified',
        Icons.school_outlined,
        false,
        4,
      ),
      (
        'Freelancers / Clients',
        '${m['freelancers'] ?? 0} / ${m['clients'] ?? 0}',
        '${m['agencies'] ?? admin.agencies.length} agencies',
        Icons.work_outline,
        false,
        4,
      ),
      (
        'Jobs & Services',
        '${m['publishedJobs'] ?? 0} / ${m['publishedServices'] ?? 0}',
        'Live listings',
        Icons.storefront_outlined,
        false,
        5,
      ),
      (
        'Active Contracts',
        '${m['activeContracts'] ?? admin.marketplaceMetrics['activeContracts'] ?? 0}',
        'Ongoing escrow',
        Icons.handshake_outlined,
        false,
        5,
      ),
      (
        'Escrow Held',
        formatMinorRupees(
          fin['escrowLiabilityMinor'] ??
              m['escrowHeldMinor'] ??
              admin.marketplaceMetrics['escrowLiabilityMinor'],
        ),
        'Held in escrow',
        Icons.lock_outline,
        false,
        6,
      ),
      (
        'Pending Payouts',
        '${m['pendingPayouts'] ?? pending['pendingPayouts'] ?? 0}',
        formatMinorRupees(fin['pendingPayoutObligationMinor']),
        Icons.payments_outlined,
        false,
        6,
      ),
      (
        'Open Disputes & Reports',
        '${m['openDisputes'] ?? admin.adminDisputes.length} / ${m['reportedContent'] ?? admin.contentReports.length}',
        '${m['failedPayments'] ?? 0} failed tx',
        Icons.gavel_outlined,
        false,
        2,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header with manual Control Centre telemetry refresh action.
        Row(
          children: [
            Expanded(
              child: Text(
                'Platform Telemetry & Governance Overview',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: admin.fetchControlOverview,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Sync Telemetry'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Responsive KPI grid: 4 columns on wide screens (`>= 900px`), 2 columns on mobile/tablet.
        LayoutBuilder(
          builder: (context, constraints) {
            // Breakpoint: switch between 4-column desktop and 2-column compact grid.
            final cols = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 560
                    ? 2
                    : 2;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: metricCards.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 108,
              ),
              itemBuilder: (_, idx) {
                final item = metricCards[idx];
                return AdminStatCard(
                  label: item.$1,
                  value: item.$2,
                  hint: item.$3,
                  icon: item.$4,
                  highlight: item.$5,
                  onTap: () => onJumpToSection(item.$6),
                );
              },
            );
          },
        ),
        const SizedBox(height: 14),
        // Financial separation card distinguishing user escrow liabilities from fee revenue.
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Financial Obligations vs Platform Revenue',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Escrow holdings and user wallet obligations are isolated liabilities — never platform fee revenue.',
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  _FinancePill(
                    label: 'Gross Captured Volume',
                    value: formatMinorRupees(fin['grossVolumeMinor']),
                  ),
                  _FinancePill(
                    label: '10% Platform Revenue',
                    value: formatMinorRupees(
                      fin['platformRevenueMinor'] ??
                          fin['platformFeeRevenueMinor'] ??
                          admin.marketplaceMetrics['platformFeeRevenueMinor'],
                    ),
                    accent: true,
                  ),
                  _FinancePill(
                    label: 'Escrow Liability',
                    value: formatMinorRupees(
                      fin['escrowLiabilityMinor'] ??
                          admin.marketplaceMetrics['escrowLiabilityMinor'],
                    ),
                  ),
                  _FinancePill(
                    label: 'Settled Payouts',
                    value: formatMinorRupees(fin['settledPayoutsMinor']),
                  ),
                  _FinancePill(
                    label: 'Pending Payout Obligation',
                    value: formatMinorRupees(fin['pendingPayoutObligationMinor']),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Actionable backlog counts linking directly into their owning console sections.
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pending Operator Actions',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: Text(
                      'KYC & Verification (${pending['kycReviews'] ?? admin.pendingKycProfiles.length})',
                    ),
                    onPressed: () => onJumpToSection(2),
                  ),
                  ActionChip(
                    label: Text(
                      'Disputes (${pending['openDisputes'] ?? admin.adminDisputes.length})',
                    ),
                    onPressed: () => onJumpToSection(2),
                  ),
                  ActionChip(
                    label: Text(
                      'Support Tickets (${pending['openTickets'] ?? admin.supportTickets.length})',
                    ),
                    onPressed: () => onJumpToSection(5),
                  ),
                  ActionChip(
                    label: Text(
                      'Content Reports (${pending['openReports'] ?? admin.contentReports.length})',
                    ),
                    onPressed: () => onJumpToSection(5),
                  ),
                  ActionChip(
                    label: Text(
                      'Failed Webhooks (${pending['failedWebhooks'] ?? 0})',
                    ),
                    onPressed: () => onJumpToSection(6),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Service dependency status badges and latency matrix from `/admin/control/system-health`.
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'System Health Matrix',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                  ),
                  AdminBadge(
                    label: (health['overall'] ?? health['status'] ?? 'LIVE')
                        .toString(),
                    background: statusBadgeColor(
                      (health['overall'] ?? health['status'] ?? 'UP').toString(),
                    ).withValues(alpha: 0.14),
                    foreground: statusBadgeColor(
                      (health['overall'] ?? health['status'] ?? 'UP').toString(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (checks.isEmpty)
                Text(
                  'Health telemetry will populate once /admin/control/system-health responds.',
                  style: TextStyle(fontSize: 12, color: muted),
                )
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: checks.map((c) {
                    final st = (c['status'] ?? 'UNKNOWN').toString();
                    final clr = statusBadgeColor(st);
                    return Container(
                      width: 210,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AdminUiTokens.border(context)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: clr,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (c['name'] ?? c['service'] ?? 'Service')
                                      .toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                                Text(
                                  '$st ${c['detail'] ?? c['latencyMs'] ?? ''}'.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 10.5, color: muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
        // Recent platform events feed (capped at 10 items), rendered only when populated.
        if (admin.controlActivity.isNotEmpty) ...[
          const SizedBox(height: 14),
          AdminCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Live Platform Activity',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 8),
                ...admin.controlActivity.take(10).map((act) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          AdminBadge(
                            label: (act['type'] ?? act['action'] ?? 'EVENT')
                                .toString(),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              (act['summary'] ??
                                      act['title'] ??
                                      act['targetId'] ??
                                      '')
                                  .toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: ink),
                            ),
                          ),
                          Text(
                            (act['createdAt'] ?? '').toString().split('T').first,
                            style: TextStyle(fontSize: 10.5, color: muted),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Compact KPI pill displaying a single financial metric inside the overview card.
class _FinancePill extends StatelessWidget {
  /// Creates a `_FinancePill`.
  const _FinancePill({
    required this.label,
    required this.value,
    this.accent = false,
  });

  /// Short metric title shown above the formatted rupee amount.
  final String label;

  /// Formatted currency string (typically in rupees).
  final String value;

  /// Highlights the pill with `AdminUiTokens.limeAccent` for primary fee revenue.
  final bool accent;

  /// Builds the pill container with adaptive surface vs. lime accent styling.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accent ? AdminUiTokens.limeAccent : AdminUiTokens.canvas(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AdminUiTokens.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: accent ? AdminUiTokens.inkPrimary : AdminUiTokens.muted(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: accent ? AdminUiTokens.inkPrimary : AdminUiTokens.ink(context),
            ),
          ),
        ],
      ),
    );
  }
}
