// ============================================================================
// admin_finance_security_tab.dart
// Purpose: Manages Finance Operations (payments, escrow refunds, payouts,
//          webhooks, invoices) and Security & Settings (posture, audit logs,
//          platform feature flags) inside the Admin Console.
// Role in app: Rendered by `AdminConsoleView` for sections 6 (Finance Ops) and
//              7 (Security & Settings), reading state from `AdminService` and
//              gating sensitive actions by `actorRole`.
// ============================================================================

import 'dart:convert';
import 'package:flutter/material.dart';
import '../../data/services/admin_service.dart';
import 'admin_ui_kit.dart';

/// Tab widget combining Finance Operations and Security & Settings sub-tabs.
class AdminFinanceSecurityTab extends StatefulWidget {
  /// Creates an `AdminFinanceSecurityTab`.
  const AdminFinanceSecurityTab({
    super.key,
    required this.admin,
    required this.actorRole,
    required this.onNotify,
    this.initialSecurityFocus = false,
  });

  /// Shared admin state service providing finance, audit, and settings data.
  final AdminService admin;

  /// Signed-in administrator role used for finance and staff capability checks.
  final String actorRole;

  /// Callback to display status/error messages in the parent console snackbar.
  final ValueChanged<String> onNotify;

  /// When `true`, opens directly on sub-tab 3 (Security & Audit) instead of 0.
  final bool initialSecurityFocus;

  /// Creates the state managing sub-tab selection and audit/setting editors.
  @override
  State<AdminFinanceSecurityTab> createState() =>
      _AdminFinanceSecurityTabState();
}

/// Manages active sub-tab switching, audit log filtering, and flag editing.
class _AdminFinanceSecurityTabState extends State<AdminFinanceSecurityTab> {
  late int _subTab = widget.initialSecurityFocus ? 3 : 0; // 0: Payments/Refunds, 1: Payouts, 2: Webhooks/Invoices, 3: Security/Audit, 4: Settings
  // Search box controller for querying immutable audit trail entries.
  final _auditSearchCtrl = TextEditingController();

  /// Syncs the active sub-tab when the parent switches between section 6 and 7.
  @override
  void didUpdateWidget(covariant AdminFinanceSecurityTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSecurityFocus != oldWidget.initialSecurityFocus) {
      setState(() => _subTab = widget.initialSecurityFocus ? 3 : 0);
    }
  }

  /// Disposes the audit log search controller.
  @override
  void dispose() {
    _auditSearchCtrl.dispose();
    super.dispose();
  }

  /// Opens a modal dialog to create or update a platform setting or feature flag.
  Future<void> _openSettingEditor([Map<String, dynamic>? existing]) async {
    // Pre-populate form controllers when editing an existing flag, or use defaults.
    final keyCtrl = TextEditingController(
      text: (existing?['key'] ?? '').toString(),
    );
    final catCtrl = TextEditingController(
      text: (existing?['category'] ?? 'PLATFORM').toString(),
    );
    final valCtrl = TextEditingController(
      text: existing != null
          ? jsonEncode(existing['valueJson'] ?? const {})
          : '{"enabled": true}',
    );
    final reasonCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Upsert Platform Setting / Feature Flag'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: keyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Setting Key (e.g. feature.escrow_enabled)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: catCtrl,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: valCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'JSON Value',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Audit Reason',
                  border: OutlineInputBorder(),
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
              try {
                // Validate that the entered value parses as a JSON object map.
                final decoded = jsonDecode(valCtrl.text.trim());
                if (decoded is! Map<String, dynamic>) {
                  widget.onNotify('Value must be a JSON object.');
                  return;
                }
                final err = await widget.admin.upsertPlatformSetting(
                  key: keyCtrl.text,
                  valueJson: decoded,
                  category: catCtrl.text.trim().isEmpty
                      ? 'PLATFORM'
                      : catCtrl.text.trim(),
                  reason: reasonCtrl.text,
                );
                widget.onNotify(err ?? 'Setting saved.');
                if (ctx.mounted) Navigator.of(ctx).pop();
              } catch (_) {
                // Surface syntax errors without closing the dialog so the admin can fix it.
                widget.onNotify('Invalid JSON object syntax.');
              }
            },
            child: const Text('Save Flag'),
          ),
        ],
      ),
    );

    // Clean up temporary dialog controllers once the dialog closes.
    keyCtrl.dispose();
    catCtrl.dispose();
    valCtrl.dispose();
    reasonCtrl.dispose();
  }

  /// Builds the sub-tab filter chips and the currently selected panel body.
  @override
  Widget build(BuildContext context) {
    final admin = widget.admin;
    final ink = AdminUiTokens.ink(context);
    final muted = AdminUiTokens.muted(context);
    // Gate payout/refund operations to authorized finance-adjudication roles.
    final canFinance = AdminService.canAdjudicateFinance(widget.actorRole);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sub-tab selector chips; each selection refreshes its backing endpoints.
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('Payments & Refunds (${admin.adminPayments.length})'),
              selected: _subTab == 0,
              onSelected: (_) {
                setState(() => _subTab = 0);
                admin.fetchFinanceOperationsAdmin();
              },
            ),
            ChoiceChip(
              label: Text('Payouts Review (${admin.adminPayouts.length})'),
              selected: _subTab == 1,
              onSelected: (_) {
                setState(() => _subTab = 1);
                admin.fetchFinanceOperationsAdmin();
              },
            ),
            ChoiceChip(
              label: Text(
                'Webhooks & Invoices (${admin.adminWebhooks.length}/${admin.adminInvoices.length})',
              ),
              selected: _subTab == 2,
              onSelected: (_) {
                setState(() => _subTab = 2);
                admin.fetchFinanceOperationsAdmin();
              },
            ),
            ChoiceChip(
              label: Text('Security & Audit (${admin.filteredAuditLogs.length})'),
              selected: _subTab == 3,
              onSelected: (_) {
                setState(() => _subTab = 3);
                admin.fetchSecurityAndSettingsAdmin();
              },
            ),
            ChoiceChip(
              label: Text('Settings & Flags (${admin.platformSettings.length})'),
              selected: _subTab == 4,
              onSelected: (_) {
                setState(() => _subTab = 4);
                admin.fetchSecurityAndSettingsAdmin();
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Guard finance sub-tabs (0-2) when the actor lacks finance adjudication permission.
        if (!canFinance && _subTab <= 2)
          AdminCard(
            child: Text(
              'Read-only finance scope: Only ADMIN, SUPER_ADMIN, and FINANCE_OPERATOR can review payouts or issue escrow refunds.',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          )
        // Sub-tab 0: Gateway payments list with escrow refund flow on captured orders.
        else if (_subTab == 0) ...[
          if (admin.adminPayments.isEmpty)
            AdminCard(
              child: Text('No gateway payment records loaded.',
                  style: TextStyle(color: muted)),
            )
          else
            ...admin.adminPayments.map((p) {
              final st = (p['status'] ?? 'PENDING').toString();
              return AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${formatMinorRupees(p['amountMinor'])} · ${p['provider'] ?? 'GATEWAY'}',
                            style: TextStyle(fontWeight: FontWeight.w800, color: ink),
                          ),
                          Text(
                            'Order: ${p['providerOrderId'] ?? p['id']} · $st',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    // Only already-captured payments are eligible for an escrow refund.
                    if (st == 'CAPTURED')
                      OutlinedButton(
                        onPressed: () async {
                          final reason = await showAdminReasonPrompt(
                            context,
                            title: 'Issue Escrow Refund',
                            hint: 'Explain why funds are refunded (min 5 chars)...',
                            confirmLabel: 'Issue Refund',
                          );
                          if (reason == null) return;
                          final err = await admin.issueEscrowRefund(
                            (p['id'] ?? '').toString(),
                            reason: reason,
                          );
                          widget.onNotify(err ?? 'Escrow refund recorded.');
                        },
                        child: const Text('Refund'),
                      ),
                  ],
                ),
              );
            }),
        // Sub-tab 1: Payout withdrawal requests with settle or fail-and-reverse actions.
        ] else if (_subTab == 1) ...[
          if (admin.adminPayouts.isEmpty)
            AdminCard(
              child: Text('No payout requests loaded.', style: TextStyle(color: muted)),
            )
          else
            ...admin.adminPayouts.map((po) {
              final st = (po['status'] ?? 'PENDING').toString();
              return AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${formatMinorRupees(po['amountMinor'])} · ${po['provider'] ?? 'PAYOUT'}',
                            style: TextStyle(fontWeight: FontWeight.w800, color: ink),
                          ),
                        ),
                        AdminBadge(label: st),
                      ],
                    ),
                    Text('Payout ID: ${po['id'] ?? ''}',
                        style: TextStyle(fontSize: 11, color: muted)),
                    // Pending/processing payouts await manual bank/UTR settlement or reversal.
                    if (st == 'PENDING' || st == 'PROCESSING') ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton(
                            onPressed: () async {
                              final reason = await showAdminReasonPrompt(
                                context,
                                title: 'Mark Payout Settled',
                                hint: 'Bank / UTR settlement verification note...',
                                confirmLabel: 'Mark Settled',
                              );
                              if (reason == null) return;
                              final err = await admin.reviewPayout(
                                (po['id'] ?? '').toString(),
                                action: 'MARK_SETTLED',
                                reason: reason,
                              );
                              widget.onNotify(err ?? 'Payout marked SETTLED.');
                            },
                            child: const Text('Mark Settled'),
                          ),
                          OutlinedButton(
                            onPressed: () async {
                              final reason = await showAdminReasonPrompt(
                                context,
                                title: 'Fail & Reverse Payout',
                                hint: 'Failure reason (credit returns to wallet)...',
                                confirmLabel: 'Reverse Payout',
                              );
                              if (reason == null) return;
                              final err = await admin.reviewPayout(
                                (po['id'] ?? '').toString(),
                                action: 'MARK_FAILED_REVERSE',
                                reason: reason,
                              );
                              widget.onNotify(err ?? 'Payout reversed.');
                            },
                            child: const Text('Fail & Reverse'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
        // Sub-tab 2: Recent webhook delivery events and 10% commission invoices.
        ] else if (_subTab == 2) ...[
          Text('Webhook Delivery Events (${admin.adminWebhooks.length})',
              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 8),
          ...admin.adminWebhooks.take(15).map((w) => AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${w['provider'] ?? ''} · ${w['eventType'] ?? w['event'] ?? 'WEBHOOK'}',
                            style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                          ),
                          Text('State: ${w['state'] ?? w['status'] ?? ''}',
                              style: TextStyle(fontSize: 11, color: muted)),
                        ],
                      ),
                    ),
                    AdminBadge(label: (w['state'] ?? 'PROCESSED').toString()),
                  ],
                ),
              )),
          const SizedBox(height: 12),
          Text('Invoices & 10% Commission (${admin.adminInvoices.length})',
              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 8),
          ...admin.adminInvoices.take(15).map((inv) => AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        inv['invoiceNumber']?.toString() ??
                            inv['id']?.toString() ??
                            'Invoice',
                        style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                      ),
                    ),
                    Text(
                      'Gross ${formatMinorRupees(inv['grossAmountMinor'])} · Fee ${formatMinorRupees(inv['platformFeeMinor'])}',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              )),
        // Sub-tab 3: Security posture summary and searchable immutable audit trail.
        ] else if (_subTab == 3) ...[
          AdminCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Security Posture',
                          style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
                      Text(
                        'Active sessions: ${admin.securityOverview['activeSessions'] ?? 0} · Frozen withdrawals: ${admin.securityOverview['frozenAccounts'] ?? 0} · Banned: ${admin.securityOverview['bannedUsers'] ?? 0}',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _auditSearchCtrl,
                  onSubmitted: (v) =>
                      admin.fetchSecurityAndSettingsAdmin(auditSearch: v),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 18),
                    hintText: 'Filter immutable audit trail...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => admin.fetchSecurityAndSettingsAdmin(
                  auditSearch: _auditSearchCtrl.text,
                ),
                child: const Text('Query Logs'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...admin.filteredAuditLogs.take(25).map((log) => AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AdminBadge(label: (log['action'] ?? 'ACTION').toString()),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${log['targetType'] ?? ''} · ${log['targetId'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Actor: ${log['actorEmail'] ?? log['actorId'] ?? 'System'} · ${(log['createdAt'] ?? '').toString().split('T').first}',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ),
              )),
        // Sub-tab 4: Platform configuration settings and feature flags (staff-only edits).
        ] else ...[
          if (AdminService.canManageStaff(widget.actorRole))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FilledButton.icon(
                onPressed: () => _openSettingEditor(),
                icon: const Icon(Icons.tune, size: 16),
                label: const Text('+ Add Setting / Feature Flag'),
              ),
            ),
          if (admin.platformSettings.isEmpty)
            AdminCard(
              child: Text('No platform settings configured yet.',
                  style: TextStyle(color: muted)),
            )
          else
            ...admin.platformSettings.map((s) => AdminCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((s['key'] ?? '').toString(),
                                style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
                            Text(
                              '${s['category'] ?? 'PLATFORM'} · ${jsonEncode(s['valueJson'] ?? const {})}',
                              style: TextStyle(fontSize: 11.5, color: muted),
                            ),
                          ],
                        ),
                      ),
                      if (AdminService.canManageStaff(widget.actorRole))
                        TextButton(
                          onPressed: () => _openSettingEditor(s),
                          child: const Text('Edit'),
                        ),
                    ],
                  ),
                )),
        ],
      ],
    );
  }
}
