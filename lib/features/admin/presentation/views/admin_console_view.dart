// ============================================================================
// admin_console_view.dart
// Purpose: Main navigation shell and quick-action views for the Institutional
//          Governance & Northstar Control Centre console.
// Role in app: Entry screen for admin-role users (`AdminConsoleView`), watching
//              `adminServiceProvider` and `academicsServiceProvider` and adapting
//              between a wide desktop navigation rail (`width >= 980`) and
//              mobile horizontal section pills.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../academics/data/services/academics_service.dart';
import '../../data/services/admin_service.dart';
import 'admin_finance_security_tab.dart';
import 'admin_marketplace_work_tab.dart';
import 'admin_overview_health_tab.dart';
import 'admin_people_orgs_tab.dart';
import 'admin_ui_kit.dart';

/// Top-level admin governance console supporting both mobile and desktop layouts.
class AdminConsoleView extends ConsumerStatefulWidget {
  /// Creates an `AdminConsoleView` for the authenticated admin `user`.
  const AdminConsoleView({
    super.key,
    this.user,
    this.onBackToDashboard,
  });

  /// Current authenticated user object (used to read the actor's role).
  final dynamic user;

  /// Optional callback to exit the admin console back to the standard dashboard.
  final VoidCallback? onBackToDashboard;

  /// Creates the mutable state managing section selection and quick forms.
  @override
  ConsumerState<AdminConsoleView> createState() => _AdminConsoleViewState();
}

/// Holds active section state, quick reconciliation controllers, and UI builders
/// for `AdminConsoleView`.
class _AdminConsoleViewState extends ConsumerState<AdminConsoleView> {
  // 0: Complaints, 1: Members, 2: Marketplace & Escrow, 3: Overview & Health,
  // 4: People & Orgs, 5: Marketplace & Work, 6: Finance Ops, 7: Security & Settings
  int _section = 3;
  // Form controllers for the legacy Marketplace & Escrow quick section (section 2).
  final _reconcileAmountCtrl = TextEditingController(text: '0');
  final _reconcileDateCtrl = TextEditingController(
    text: DateTime.now().toIso8601String().substring(0, 10),
  );
  final _disputeNoteCtrl = TextEditingController();
  String _reconcileProvider = 'RAZORPAY_ROUTE';

  /// Role string of the signed-in administrator, defaulting to `'ADMIN'`.
  String get _actorRole => (widget.user?.role as String?) ?? 'ADMIN';

  /// Disposes form text controllers when the admin console leaves the widget tree.
  @override
  void dispose() {
    _reconcileAmountCtrl.dispose();
    _reconcileDateCtrl.dispose();
    _disputeNoteCtrl.dispose();
    super.dispose();
  }

  /// Displays a floating snackbar notification above the bottom navigation bar.
  void _notify(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
        content: Text(msg),
      ),
    );
  }

  // Sub-tab index passed into `AdminPeopleOrgsTab` (3 = ID Verify Queue).
  int _peopleInitialSubTab = 0;

  /// Jumps directly to the People & Orgs tab focused on the Student ID queue.
  void _openIdVerificationsQueue() {
    setState(() {
      _peopleInitialSubTab = 3;
      _section = 4;
    });
    ref.read(adminServiceProvider).fetchControlUsers();
  }

  /// Switches the active console section and lazily fetches its required data.
  void _selectSection(int idx) {
    setState(() {
      // Reset deep-linked People sub-tab when navigating fresh into section 4.
      if (idx == 4 && _section != 4) {
        _peopleInitialSubTab = 0;
      }
      _section = idx;
    });
    final admin = ref.read(adminServiceProvider);
    // Trigger section-specific telemetry loads so views stay up to date.
    switch (idx) {
      case 3:
        admin.fetchControlOverview();
        break;
      case 4:
        admin.fetchControlUsers();
        break;
      case 5:
        admin.fetchMarketplaceCatalogAdmin();
        admin.fetchWorkAndSupportAdmin();
        break;
      case 6:
        admin.fetchFinanceOperationsAdmin();
        break;
      case 7:
        admin.fetchSecurityAndSettingsAdmin();
        break;
      default:
        break;
    }
  }

  /// Refreshes legacy overview, Control Centre telemetry, and campus academics data.
  Future<void> _refreshAll(AdminService admin, AcademicsService academics) async {
    await Future.wait([
      admin.fetchOverview(),
      admin.fetchControlOverview(),
      academics.fetchAll(),
    ]);
  }

  /// Builds navigation metadata with live badge counts for console sections.
  List<({int id, String label, IconData icon})> _navItems(
    AdminService admin,
    AcademicsService academics,
  ) =>
      [
        (
          id: 3,
          label: 'Overview & Health',
          icon: Icons.monitor_heart_outlined,
        ),
        (
          id: 0,
          label: 'Complaints (${academics.complaints.length})',
          icon: Icons.support_agent_outlined,
        ),
        (
          id: 1,
          label: 'Members (${admin.users.length})',
          icon: Icons.people_outline,
        ),
        (
          id: 2,
          label: 'Marketplace & Escrow (${admin.adminDisputes.length})',
          icon: Icons.gavel_outlined,
        ),
        (
          id: 4,
          label: 'People & Orgs',
          icon: Icons.admin_panel_settings_outlined,
        ),
        (
          id: 5,
          label: 'Marketplace & Work',
          icon: Icons.storefront_outlined,
        ),
        (
          id: 6,
          label: 'Finance Ops',
          icon: Icons.account_balance_wallet_outlined,
        ),
        (
          id: 7,
          label: 'Security & Settings',
          icon: Icons.shield_outlined,
        ),
      ];

  /// Builds the responsive admin shell with desktop sidebar or mobile pills.
  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(adminServiceProvider);
    final academics = ref.watch(academicsServiceProvider);
    // Breakpoint: render persistent left rail on desktop/tablet (`>= 980px`).
    final isWide = MediaQuery.sizeOf(context).width >= 980;
    final items = _navItems(admin, academics);

    // Main scrollable workspace shared across both mobile and desktop layouts.
    final mainScroll = Container(
      color: AdminUiTokens.canvas(context),
      child: RefreshIndicator(
        onRefresh: () => _refreshAll(admin, academics),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
          children: [
            _buildTopGovernanceHeader(context, admin, academics),
            const SizedBox(height: 14),
            // On compact screens, show horizontally scrollable section chips.
            if (!isWide) ...[
              _buildCompactSectionPills(items),
              const SizedBox(height: 14),
            ],
            // Show initial loading spinner until overview telemetry settles.
            if (admin.isLoading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              _buildSectionBody(context, admin, academics),
          ],
        ),
      ),
    );

    // Mobile/narrow layout returns the scrollable body directly.
    if (!isWide) return mainScroll;

    // Desktop/wide layout pairs the fixed navigation rail with the main pane.
    return Container(
      color: AdminUiTokens.canvas(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDesktopAdminRail(context, admin, academics, items),
          Expanded(child: mainScroll),
        ],
      ),
    );
  }

  /// Builds the fixed-width left navigation rail shown on screens `>= 980px`.
  Widget _buildDesktopAdminRail(
    BuildContext context,
    AdminService admin,
    AcademicsService academics,
    List<({int id, String label, IconData icon})> items,
  ) {
    final ink = AdminUiTokens.ink(context);
    final muted = AdminUiTokens.muted(context);

    return Container(
      width: 248,
      decoration: BoxDecoration(
        color: AdminUiTokens.surface(context),
        border: Border(
          right: BorderSide(color: AdminUiTokens.border(context)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Rail header: optional dashboard exit button and active admin role badge.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.onBackToDashboard != null) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: widget.onBackToDashboard,
                      icon: const Icon(Icons.arrow_back_rounded, size: 16),
                      label: const Text('Dashboard'),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Text(
                  'NORTHSTAR CONTROL',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 4),
                AdminBadge(
                  label: _actorRole,
                  background: AdminUiTokens.limeAccent,
                  foreground: AdminUiTokens.inkPrimary,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Scrollable list of section links highlighting the active `_section`.
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              children: items.map((item) {
                final selected = _section == item.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: selected
                        ? AdminUiTokens.limeAccent
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _selectSection(item.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        child: Row(
                          children: [
                            Icon(
                              item.icon,
                              size: 17,
                              color: selected ? AdminUiTokens.inkPrimary : muted,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight:
                                      selected ? FontWeight.w800 : FontWeight.w600,
                                  color:
                                      selected ? AdminUiTokens.inkPrimary : ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(height: 1),
          // Rail footer action to refresh all console telemetry.
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => _refreshAll(admin, academics),
                  icon: const Icon(Icons.sync, size: 16),
                  label: const Text('Sync Control Centre'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the institutional header card with scope badge, quick queue button,
  /// manual refresh, and verified campus email domains.
  Widget _buildTopGovernanceHeader(
    BuildContext context,
    AdminService admin,
    AcademicsService academics,
  ) {
    final ink = AdminUiTokens.ink(context);
    final muted = AdminUiTokens.muted(context);

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.onBackToDashboard != null) ...[
                    OutlinedButton.icon(
                      onPressed: widget.onBackToDashboard,
                      icon: const Icon(Icons.arrow_back_rounded, size: 15),
                      label: const Text('← Dashboard'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'INSTITUTIONAL GOVERNANCE · CONTROL CENTRE',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        admin.universityName,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              // Right-aligned governance scope pill and quick-access action buttons.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AdminBadge(
                    label: AdminService.isCampusScoped(_actorRole)
                        ? 'CAMPUS SCOPE · $_actorRole'
                        : 'GLOBAL CONTROL · $_actorRole',
                    background: AdminUiTokens.limeAccent,
                    foreground: AdminUiTokens.inkPrimary,
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _openIdVerificationsQueue,
                    icon: const Icon(Icons.verified_user_outlined, size: 16),
                    label: const Text('ID Verify Queue'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _refreshAll(admin, academics),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
            ],
          ),
          // Display verified institutional email domains when available.
          if (admin.domains.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: admin.domains
                  .map((d) => AdminBadge(label: '@$d'))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  /// Builds horizontally scrollable section chips for narrow/mobile viewports.
  Widget _buildCompactSectionPills(
    List<({int id, String label, IconData icon})> items,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items
            .map(
              (item) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: Icon(item.icon, size: 15),
                  label: Text(item.label),
                  selected: _section == item.id,
                  selectedColor: AdminUiTokens.limeAccent,
                  onSelected: (_) => _selectSection(item.id),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  /// Renders the active section body based on `_section`.
  Widget _buildSectionBody(
    BuildContext context,
    AdminService admin,
    AcademicsService academics,
  ) {
    final textMain = AdminUiTokens.ink(context);
    final textMuted = AdminUiTokens.muted(context);

    // Sections 0-2 are inline legacy quick views; sections 3-7 are full tabs.
    switch (_section) {
      case 0:
        return _buildComplaintsSection(academics, textMain, textMuted);
      case 1:
        return _buildMembersQuickSection(admin, textMain, textMuted);
      case 2:
        return _buildMarketplaceEscrowSection(admin, textMain, textMuted);
      case 3:
        return AdminOverviewHealthTab(
          admin: admin,
          onJumpToSection: _selectSection,
        );
      case 4:
        return AdminPeopleOrgsTab(
          admin: admin,
          actorRole: _actorRole,
          onNotify: _notify,
          initialSubTab: _peopleInitialSubTab,
        );
      case 5:
        return AdminMarketplaceWorkTab(
          admin: admin,
          actorRole: _actorRole,
          onNotify: _notify,
        );
      case 6:
        return AdminFinanceSecurityTab(
          admin: admin,
          actorRole: _actorRole,
          onNotify: _notify,
        );
      case 7:
        return AdminFinanceSecurityTab(
          admin: admin,
          actorRole: _actorRole,
          onNotify: _notify,
          initialSecurityFocus: true,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  /// Builds section 0: campus student grievances with review and resolve actions.
  Widget _buildComplaintsSection(
    AcademicsService academics,
    Color textMain,
    Color textMuted,
  ) {
    if (academics.complaints.isEmpty) {
      return AdminCard(
        child: Text(
          'No pending student grievances.',
          style: TextStyle(color: textMuted),
        ),
      );
    }
    return Column(
      children: academics.complaints
          .map(
            (c) => AdminCard(
              margin: const EdgeInsets.only(bottom: 10),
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
                      AdminBadge(
                        label: c.status,
                        background: statusBadgeColor(c.status)
                            .withValues(alpha: 0.14),
                        foreground: statusBadgeColor(c.status),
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
                  // Allow status progression until the complaint reaches `RESOLVED`.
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
                          onPressed: () =>
                              academics.updateComplaintStatus(c.id, 'RESOLVED'),
                          child: const Text('Resolve'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  /// Builds section 1: quick campus roster with one-tap status toggle.
  Widget _buildMembersQuickSection(
    AdminService admin,
    Color textMain,
    Color textMuted,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminCard(
          margin: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Quick Campus Roster (${admin.users.length})',
                  style: TextStyle(fontWeight: FontWeight.w800, color: textMain),
                ),
              ),
              FilledButton.tonal(
                onPressed: () => _selectSection(4),
                child: const Text('Open Full People & Governance'),
              ),
            ],
          ),
        ),
        ...admin.users.map(
          (u) => AdminCard(
            margin: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AdminUiTokens.limeAccent,
                  child: Text(
                    u.fullName.isNotEmpty ? u.fullName[0].toUpperCase() : 'U',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AdminUiTokens.inkPrimary,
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
                        style: TextStyle(fontSize: 11.5, color: textMuted),
                      ),
                    ],
                  ),
                ),
                // Toggle between `ACTIVE` and `SUSPENDED` account status.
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
          ),
        ),
      ],
    );
  }

  /// Builds section 2: legacy marketplace summary, KYC queue, disputes,
  /// settlement reconciliation, and quick listing moderation.
  Widget _buildMarketplaceEscrowSection(
    AdminService admin,
    Color textMain,
    Color textMuted,
  ) {
    final border = AdminUiTokens.border(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Marketplace summary counters and shortcut into full Finance Ops.
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Northstar Marketplace Governance',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _selectSection(6),
                    child: const Text('Full Finance Ops →'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text('Open Jobs: ${admin.marketplaceMetrics['openJobs'] ?? 0}'),
                  Text(
                      'Active Contracts: ${admin.marketplaceMetrics['activeContracts'] ?? 0}'),
                  Text(
                      'Open Disputes: ${admin.marketplaceMetrics['openDisputes'] ?? 0}'),
                  Text(
                    'Escrow Held: ${formatMinorRupees(admin.marketplaceMetrics['escrowLiabilityMinor'])}',
                  ),
                  Text(
                    'Fees Earned: ${formatMinorRupees(admin.marketplaceMetrics['platformFeeRevenueMinor'])}',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Combined queue of pending freelancer KYC profiles and payout bank accounts.
        AdminCard(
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
        // Open and historical escrow disputes with release/refund controls.
        AdminCard(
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
                  // Only disputes still open or under review can be adjudicated.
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
        // Daily gateway settlement reconciliation form and recent job moderation.
        AdminCard(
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
                  // Convert whole rupee input into minor currency units (paise).
                  final rupees =
                      int.tryParse(_reconcileAmountCtrl.text.trim()) ?? 0;
                  final err = await admin.reconcileSettlement(
                    provider: _reconcileProvider,
                    settlementDateIso:
                        '${_reconcileDateCtrl.text.trim()}T00:00:00.000Z',
                    providerTotalMinor: rupees * 100,
                  );
                  _notify(err ?? 'Reconciliation recorded.');
                },
                child: const Text('Run Reconciliation'),
              ),
              // Preview up to 4 recent jobs with quick moderate/restore toggles.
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
    );
  }
}
