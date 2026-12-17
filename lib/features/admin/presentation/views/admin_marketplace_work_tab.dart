// ============================================================================
// admin_marketplace_work_tab.dart
// Purpose: Manages marketplace moderation (jobs, services, reviews, portfolios),
//          skill categories, contract milestone inspection, support tickets,
//          and content abuse reports.
// Role in app: Rendered by `AdminConsoleView` for section 5 (`Marketplace & Work`),
//              invoking catalog and support mutations on `AdminService`.
// ============================================================================

import 'package:flutter/material.dart';
import '../../data/services/admin_service.dart';
import 'admin_ui_kit.dart';

/// Tab widget for moderating marketplace catalog entities, inspecting
/// contracts, and resolving support tickets or abuse reports.
class AdminMarketplaceWorkTab extends StatefulWidget {
  /// Creates an `AdminMarketplaceWorkTab`.
  const AdminMarketplaceWorkTab({
    super.key,
    required this.admin,
    required this.actorRole,
    required this.onNotify,
  });

  /// Shared admin service storing marketplace, contract, and support lists.
  final AdminService admin;

  /// Signed-in administrator role used to gate category creation/editing.
  final String actorRole;

  /// Callback to display status or error feedback in the parent snackbar.
  final ValueChanged<String> onNotify;

  /// Creates the state holding the active sub-tab index and modal helpers.
  @override
  State<AdminMarketplaceWorkTab> createState() => _AdminMarketplaceWorkTabState();
}

/// Manages sub-tab navigation, moderation prompts, and category/contract dialogs.
class _AdminMarketplaceWorkTabState extends State<AdminMarketplaceWorkTab> {
  int _subTab = 0; // 0: Jobs/Services, 1: Reviews/Portfolios, 2: Categories, 3: Contracts, 4: Tickets/Reports

  /// Prompts for an audit reason and toggles moderation state for an entity.
  Future<void> _moderate(String type, String id, bool currentlyModerated) async {
    // Flip between hiding (`MODERATE`) and un-hiding (`RESTORE`) the item.
    final action = currentlyModerated ? 'RESTORE' : 'MODERATE';
    final reason = await showAdminReasonPrompt(
      context,
      title: '$action $type',
      hint: 'Enter audit moderation reason (min 3 chars)...',
      confirmLabel: action,
    );
    if (reason == null) return;
    final err = await widget.admin.moderateControlEntity(
      entityType: type,
      entityId: id,
      action: action,
      reason: reason,
    );
    widget.onNotify(err ?? '$type $action completed.');
  }

  /// Opens a modal form to create or update a marketplace skill category.
  Future<void> _openCreateCategoryDialog() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final skillsCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Upsert Marketplace Category'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Category Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: skillsCtrl,
              decoration: const InputDecoration(
                labelText: 'Skills (comma separated)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              // Parse comma-separated skill tags into a cleaned non-empty list.
              final skills = skillsCtrl.text
                  .split(',')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              final err = await widget.admin.upsertCategory(
                name: nameCtrl.text.trim(),
                description: descCtrl.text.trim(),
                skills: skills,
              );
              widget.onNotify(err ?? 'Category saved.');
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save Category'),
          ),
        ],
      ),
    );
    // Dispose dialog text controllers once the modal closes.
    nameCtrl.dispose();
    descCtrl.dispose();
    skillsCtrl.dispose();
  }

  /// Builds the sub-tab chips and the active moderation/work queue view.
  @override
  Widget build(BuildContext context) {
    final admin = widget.admin;
    final ink = AdminUiTokens.ink(context);
    final muted = AdminUiTokens.muted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sub-tab selector chips that trigger a refresh for the chosen view.
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text(
                'Jobs & Services (${admin.adminJobs.length + admin.adminServices.length})',
              ),
              selected: _subTab == 0,
              onSelected: (_) {
                setState(() => _subTab = 0);
                admin.fetchMarketplaceCatalogAdmin();
              },
            ),
            ChoiceChip(
              label: Text(
                'Reviews & Portfolios (${admin.adminReviews.length + admin.adminPortfolios.length})',
              ),
              selected: _subTab == 1,
              onSelected: (_) {
                setState(() => _subTab = 1);
                admin.fetchMarketplaceCatalogAdmin();
              },
            ),
            ChoiceChip(
              label: Text('Categories (${admin.adminCategories.length})'),
              selected: _subTab == 2,
              onSelected: (_) {
                setState(() => _subTab = 2);
                admin.fetchMarketplaceCatalogAdmin();
              },
            ),
            ChoiceChip(
              label: Text('Contracts (${admin.adminContracts.length})'),
              selected: _subTab == 3,
              onSelected: (_) {
                setState(() => _subTab = 3);
                admin.fetchWorkAndSupportAdmin();
              },
            ),
            ChoiceChip(
              label: Text(
                'Tickets & Reports (${admin.supportTickets.length + admin.contentReports.length})',
              ),
              selected: _subTab == 4,
              onSelected: (_) {
                setState(() => _subTab = 4);
                admin.fetchWorkAndSupportAdmin();
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Sub-tab 0: Project Jobs and Service Packages with moderate/restore buttons.
        if (_subTab == 0) ...[
          Text('Project Jobs (${admin.adminJobs.length})',
              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 8),
          if (admin.adminJobs.isEmpty)
            AdminCard(child: Text('No jobs indexed.', style: TextStyle(color: muted)))
          else
            ...admin.adminJobs.map((j) {
              final isMod = j['isModerated'] == true;
              return AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text((j['title'] ?? 'Job').toString(),
                              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
                          Text(
                            '${j['status'] ?? ''} · ${isMod ? 'MODERATED' : 'LIVE'}',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          _moderate('JOB', (j['id'] ?? '').toString(), isMod),
                      child: Text(isMod ? 'Restore' : 'Moderate'),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 12),
          Text('Service Packages (${admin.adminServices.length})',
              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 8),
          if (admin.adminServices.isEmpty)
            AdminCard(
                child: Text('No service packages indexed.',
                    style: TextStyle(color: muted)))
          else
            ...admin.adminServices.map((s) {
              final isMod = s['isModerated'] == true || s['status'] == 'MODERATED';
              return AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text((s['title'] ?? 'Service').toString(),
                              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
                          Text('${s['status'] ?? ''} · ${s['category'] ?? ''}',
                              style: TextStyle(fontSize: 11.5, color: muted)),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          _moderate('SERVICE', (s['id'] ?? '').toString(), isMod),
                      child: Text(isMod ? 'Restore' : 'Moderate'),
                    ),
                  ],
                ),
              );
            }),
        // Sub-tab 1: Freelancer Reviews and Portfolio Showcase items moderation.
        ] else if (_subTab == 1) ...[
          Text('Reviews (${admin.adminReviews.length})',
              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 8),
          ...admin.adminReviews.map((r) {
            final isMod = r['isModerated'] == true;
            return AdminCard(
              margin: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('★ ${r['rating'] ?? 5} · ${r['comment'] ?? ''}',
                            style: TextStyle(fontWeight: FontWeight.w700, color: ink)),
                        Text(isMod ? 'Hidden (Moderated)' : 'Visible on profile',
                            style: TextStyle(fontSize: 11, color: muted)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        _moderate('REVIEW', (r['id'] ?? '').toString(), isMod),
                    child: Text(isMod ? 'Restore' : 'Moderate'),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 10),
          Text('Portfolio Showcase Items (${admin.adminPortfolios.length})',
              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 8),
          ...admin.adminPortfolios.map((p) {
            final isMod = p['isModerated'] == true;
            return AdminCard(
              margin: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text((p['title'] ?? 'Portfolio item').toString(),
                        style: TextStyle(fontWeight: FontWeight.w700, color: ink)),
                  ),
                  TextButton(
                    onPressed: () =>
                        _moderate('PORTFOLIO', (p['id'] ?? '').toString(), isMod),
                    child: Text(isMod ? 'Restore' : 'Moderate'),
                  ),
                ],
              ),
            );
          }),
        // Sub-tab 2: Marketplace categories list with staff-only upsert button.
        ] else if (_subTab == 2) ...[
          if (AdminService.canManageStaff(widget.actorRole))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FilledButton.icon(
                onPressed: _openCreateCategoryDialog,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add / Update Category'),
              ),
            ),
          ...admin.adminCategories.map((c) => AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((c['name'] ?? 'Category').toString(),
                        style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
                    if (c['description'] != null)
                      Text(c['description'].toString(),
                          style: TextStyle(fontSize: 12, color: muted)),
                  ],
                ),
              )),
        // Sub-tab 3: Active/historical contracts with modal milestone inspection.
        ] else if (_subTab == 3) ...[
          if (admin.adminContracts.isEmpty)
            AdminCard(
              child: Text('No contracts returned.', style: TextStyle(color: muted)),
            )
          else
            ...admin.adminContracts.map((c) {
              final st = (c['status'] ?? 'ACTIVE').toString();
              return AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (c['title'] ?? c['job']?['title'] ?? 'Contract')
                                .toString(),
                            style: TextStyle(fontWeight: FontWeight.w800, color: ink),
                          ),
                          Text(
                            'Total: ${formatMinorRupees(c['totalAmountMinor'])} · ${c['currency'] ?? 'INR'}',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    AdminBadge(label: st),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () async {
                        // Fetch full contract details and verify context before opening dialog.
                        final detail = await admin
                            .fetchContractDetail((c['id'] ?? '').toString());
                        if (!context.mounted || detail == null) return;
                        final ms = (detail['milestones'] is List)
                            ? (detail['milestones'] as List)
                            : const [];
                        await showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text((detail['title'] ?? 'Contract Detail').toString()),
                            content: SizedBox(
                              width: 420,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Status: ${detail['status'] ?? ''}'),
                                  Text('Milestones: ${ms.length}'),
                                  const SizedBox(height: 8),
                                  ...ms.whereType<Map<String, dynamic>>().map(
                                        (m) => Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 3),
                                          child: Text(
                                            '• ${m['title']} — ${m['status']} (${formatMinorRupees(m['amountMinor'])})',
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                      ),
                                ],
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        );
                      },
                      child: const Text('Inspect'),
                    ),
                  ],
                ),
              );
            }),
        // Sub-tab 4: Support Tickets triage and Content Abuse Report resolution.
        ] else ...[
          Text('Support Tickets (${admin.supportTickets.length})',
              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 8),
          if (admin.supportTickets.isEmpty)
            AdminCard(
                child: Text('No support tickets.', style: TextStyle(color: muted)))
          else
            ...admin.supportTickets.map((t) {
              final st = (t['status'] ?? 'OPEN').toString();
              return AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text((t['subject'] ?? 'Ticket').toString(),
                              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
                        ),
                        AdminBadge(label: '$st · ${t['priority'] ?? 'MEDIUM'}'),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text((t['description'] ?? '').toString(),
                        style: TextStyle(fontSize: 12, color: muted)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () async {
                            final err = await admin.updateSupportTicket(
                              (t['id'] ?? '').toString(),
                              status: 'IN_PROGRESS',
                            );
                            widget.onNotify(err ?? 'Ticket marked IN_PROGRESS.');
                          },
                          child: const Text('In Progress'),
                        ),
                        FilledButton(
                          onPressed: () async {
                            final note = await showAdminReasonPrompt(
                              context,
                              title: 'Resolve Ticket',
                              hint: 'Resolution notes...',
                              confirmLabel: 'Resolve',
                            );
                            if (note == null) return;
                            final err = await admin.updateSupportTicket(
                              (t['id'] ?? '').toString(),
                              status: 'RESOLVED',
                              resolutionNotes: note,
                            );
                            widget.onNotify(err ?? 'Ticket resolved.');
                          },
                          child: const Text('Resolve'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 12),
          Text('Content Abuse Reports (${admin.contentReports.length})',
              style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 8),
          if (admin.contentReports.isEmpty)
            AdminCard(
                child: Text('No content reports.', style: TextStyle(color: muted)))
          else
            ...admin.contentReports.map((rep) {
              final st = (rep['status'] ?? 'OPEN').toString();
              return AdminCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${rep['entityType'] ?? 'ITEM'} · ${rep['reason'] ?? ''}',
                            style: TextStyle(fontWeight: FontWeight.w800, color: ink),
                          ),
                          Text('Status: $st · ${rep['details'] ?? ''}',
                              style: TextStyle(fontSize: 11.5, color: muted)),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final note = await showAdminReasonPrompt(
                          context,
                          title: 'Action Content Report',
                          hint: 'Audit note...',
                          confirmLabel: 'Mark Action Taken',
                        );
                        if (note == null) return;
                        final err = await admin.updateContentReport(
                          (rep['id'] ?? '').toString(),
                          status: 'ACTION_TAKEN',
                          resolutionNote: note,
                        );
                        widget.onNotify(err ?? 'Report updated.');
                      },
                      child: const Text('Resolve'),
                    ),
                  ],
                ),
              );
            }),
        ],
      ],
    );
  }
}
