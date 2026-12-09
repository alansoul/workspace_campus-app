import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../data/services/admin_service.dart';
import 'admin_ui_kit.dart';

class AdminPeopleOrgsTab extends StatefulWidget {
  const AdminPeopleOrgsTab({
    super.key,
    required this.admin,
    required this.actorRole,
    required this.onNotify,
    this.initialSubTab = 0,
  });

  final AdminService admin;
  final String actorRole;
  final ValueChanged<String> onNotify;
  final int initialSubTab;

  @override
  State<AdminPeopleOrgsTab> createState() => _AdminPeopleOrgsTabState();
}

class _AdminPeopleOrgsTabState extends State<AdminPeopleOrgsTab> {
  late int _subTab = widget.initialSubTab; // 0: Users, 1: Agencies, 2: Universities, 3: ID Verify
  final _searchCtrl = TextEditingController();
  String _statusFilter = 'ALL';
  String _segmentFilter = 'ALL';
  List<Map<String, dynamic>> _verifications = [];
  String _verificationStatusFilter = 'PENDING';
  bool _loadingVerifications = false;

  @override
  void initState() {
    super.initState();
    if (_subTab == 3) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reloadVerifications();
      });
    }
  }

  @override
  void didUpdateWidget(covariant AdminPeopleOrgsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubTab != oldWidget.initialSubTab) {
      setState(() => _subTab = widget.initialSubTab);
      if (widget.initialSubTab == 3) {
        _reloadVerifications();
      }
    }
  }

  Future<void> _reloadVerifications() async {
    setState(() => _loadingVerifications = true);
    final rows = await widget.admin.fetchStudentVerifications(
      status: _verificationStatusFilter,
    );
    if (!mounted) return;
    setState(() {
      _verifications = rows;
      _loadingVerifications = false;
    });
  }

  Future<void> _openProtectedIdUrl(String rawUrl) async {
    var trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;
    if (trimmed.startsWith('/api/')) {
      trimmed = '${ApiEndpoints.socketUrl}$trimmed';
    } else if (trimmed.startsWith('/')) {
      trimmed = '${ApiEndpoints.baseUrl}$trimmed';
    }
    if (trimmed.contains('/api/chat/files/')) {
      try {
        final token = await SecureStorageService(
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
            iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
          ),
        ).getAccessToken();
        if (token != null && token.trim().isNotEmpty) {
          final sep = trimmed.contains('?') ? '&' : '?';
          trimmed = '$trimmed${sep}token=${Uri.encodeQueryComponent(token.trim())}';
        }
      } catch (_) {}
    }
    if (!mounted) return;
    await openExternalUrlSafely(context, trimmed);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reloadUsers() async {
    await widget.admin.fetchControlUsers(
      search: _searchCtrl.text,
      status: _statusFilter,
      segment: _segmentFilter,
    );
  }

  Future<void> _openUserGovernanceSheet(Map<String, dynamic> user) async {
    final userId = (user['id'] ?? '').toString();
    await widget.admin.fetchUserDetail(userId);
    if (!mounted) return;
    final detail = widget.admin.selectedUserDetail ?? user;
    var status = (detail['status'] ?? 'ACTIVE').toString();
    var mktRestricted = detail['isMarketplaceRestricted'] == true;
    var msgRestricted = detail['isMessagingRestricted'] == true;
    var withdrawalFrozen = detail['isWithdrawalFrozen'] == true;
    var roleVal = (detail['role'] ?? 'STUDENT').toString();
    final notesCtrl = TextEditingController(
      text: (detail['adminNotes'] ?? '').toString(),
    );
    final reasonCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text('Govern · ${detail['fullName'] ?? detail['email'] ?? 'User'}'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${detail['email'] ?? ''} · Role: ${detail['role'] ?? 'STUDENT'}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: const [
                      'ACTIVE',
                      'SUSPENDED',
                      'RESTRICTED',
                      'BANNED',
                    ].contains(status)
                        ? status
                        : 'ACTIVE',
                    decoration: const InputDecoration(
                      labelText: 'Account Status',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'ACTIVE', child: Text('ACTIVE')),
                      DropdownMenuItem(value: 'RESTRICTED', child: Text('RESTRICTED')),
                      DropdownMenuItem(value: 'SUSPENDED', child: Text('SUSPENDED')),
                      DropdownMenuItem(value: 'BANNED', child: Text('BANNED')),
                    ],
                    onChanged: (v) {
                      if (v != null) setModalState(() => status = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Restrict Marketplace'),
                    value: mktRestricted,
                    onChanged: (v) => setModalState(() => mktRestricted = v),
                  ),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Restrict Messaging'),
                    value: msgRestricted,
                    onChanged: (v) => setModalState(() => msgRestricted = v),
                  ),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Freeze Wallet Withdrawals'),
                    value: withdrawalFrozen,
                    onChanged: (v) => setModalState(() => withdrawalFrozen = v),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Admin Internal Notes',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Audit Reason (min 3 chars, required)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final nextVerified =
                              detail['studentVerificationStatus'] != 'VERIFIED';
                          final err = await widget.admin.verifyStudent(
                            userId,
                            verified: nextVerified,
                            reason: reasonCtrl.text.trim().isEmpty
                                ? 'Admin verification review'
                                : reasonCtrl.text.trim(),
                          );
                          widget.onNotify(
                            err ??
                                (nextVerified
                                    ? 'Student marked verified.'
                                    : 'Student verification revoked.'),
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        icon: const Icon(Icons.verified_outlined, size: 16),
                        label: Text(
                          detail['studentVerificationStatus'] == 'VERIFIED'
                              ? 'Unverify Student'
                              : 'Verify Student',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final err = await widget.admin.revokeUserSessions(userId);
                          widget.onNotify(err ?? 'Active sessions revoked.');
                        },
                        icon: const Icon(Icons.logout, size: 16),
                        label: const Text('Revoke Sessions'),
                      ),
                    ],
                  ),
                  if (AdminService.canManageStaff(widget.actorRole)) ...[
                    const Divider(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: const [
                              'STUDENT',
                              'CAMPUS_ADMIN',
                              'SUPPORT_OPERATOR',
                              'FINANCE_OPERATOR',
                              'ADMIN',
                              'SUPER_ADMIN',
                            ].contains(roleVal)
                                ? roleVal
                                : 'STUDENT',
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'Assign Staff Role',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'STUDENT', child: Text('STUDENT')),
                              DropdownMenuItem(
                                  value: 'CAMPUS_ADMIN', child: Text('CAMPUS_ADMIN')),
                              DropdownMenuItem(
                                  value: 'SUPPORT_OPERATOR',
                                  child: Text('SUPPORT_OPERATOR')),
                              DropdownMenuItem(
                                  value: 'FINANCE_OPERATOR',
                                  child: Text('FINANCE_OPERATOR')),
                              DropdownMenuItem(value: 'ADMIN', child: Text('ADMIN')),
                              DropdownMenuItem(
                                  value: 'SUPER_ADMIN', child: Text('SUPER_ADMIN')),
                            ],
                            onChanged: (v) {
                              if (v != null) setModalState(() => roleVal = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: () async {
                            final reason = reasonCtrl.text.trim();
                            if (reason.length < 3) {
                              widget.onNotify('Enter an audit reason first.');
                              return;
                            }
                            final err = await widget.admin.assignStaffRole(
                              userId,
                              role: roleVal,
                              reason: reason,
                            );
                            widget.onNotify(err ?? 'Role updated to $roleVal.');
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                          child: const Text('Assign Role'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () async {
                final reason = reasonCtrl.text.trim();
                if (reason.length < 3) {
                  widget.onNotify('Please provide an audit reason (min 3 chars).');
                  return;
                }
                final err = await widget.admin.updateUserGovernance(
                  userId,
                  status: status,
                  isMarketplaceRestricted: mktRestricted,
                  isMessagingRestricted: msgRestricted,
                  isWithdrawalFrozen: withdrawalFrozen,
                  adminNotes: notesCtrl.text.trim(),
                  reason: reason,
                );
                widget.onNotify(err ?? 'User governance updated.');
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Governance'),
            ),
          ],
        ),
      ),
    );
    notesCtrl.dispose();
    reasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final admin = widget.admin;
    final ink = AdminUiTokens.ink(context);
    final muted = AdminUiTokens.muted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('Users (${admin.controlUsersTotal})'),
              selected: _subTab == 0,
              onSelected: (_) => setState(() => _subTab = 0),
            ),
            ChoiceChip(
              label: Text('Agencies (${admin.agencies.length})'),
              selected: _subTab == 1,
              onSelected: (_) {
                setState(() => _subTab = 1);
                admin.fetchAgencies();
              },
            ),
            ChoiceChip(
              label: Text('Universities (${admin.universities.length})'),
              selected: _subTab == 2,
              onSelected: (_) {
                setState(() => _subTab = 2);
                admin.fetchUniversities();
              },
            ),
            ChoiceChip(
              label: Text('ID Verify (${_verifications.length})'),
              selected: _subTab == 3,
              onSelected: (_) {
                setState(() => _subTab = 3);
                _reloadVerifications();
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_subTab == 0) ...[
          AdminCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onSubmitted: (_) => _reloadUsers(),
                        decoration: InputDecoration(
                          isDense: true,
                          prefixIcon: const Icon(Icons.search, size: 18),
                          hintText: 'Search users by name, email, or branch...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _reloadUsers,
                      child: const Text('Filter'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final seg in [
                      'ALL',
                      'STUDENT',
                      'FREELANCER',
                      'CLIENT',
                      'STAFF',
                    ])
                      ChoiceChip(
                        label: Text(seg),
                        selected: _segmentFilter == seg,
                        onSelected: (_) {
                          setState(() => _segmentFilter = seg);
                          _reloadUsers();
                        },
                      ),
                    const SizedBox(width: 6),
                    for (final st in [
                      'ALL',
                      'ACTIVE',
                      'RESTRICTED',
                      'SUSPENDED',
                      'BANNED',
                    ])
                      FilterChip(
                        label: Text(st),
                        selected: _statusFilter == st,
                        onSelected: (_) {
                          setState(() => _statusFilter = st);
                          _reloadUsers();
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (admin.controlUsers.isEmpty)
            AdminCard(
              child: Text(
                'No matching users loaded. Tap Filter or Sync Telemetry to query /admin/control/users.',
                style: TextStyle(color: muted),
              ),
            )
          else
            ...admin.controlUsers.map((u) {
              final st = (u['status'] ?? 'ACTIVE').toString();
              final stColor = statusBadgeColor(st);
              return AdminCard(
                margin: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AdminUiTokens.limeAccent,
                      child: Text(
                        ((u['fullName'] ?? 'U').toString().isNotEmpty
                                ? (u['fullName'] ?? 'U').toString()[0]
                                : 'U')
                            .toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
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
                            (u['fullName'] ?? 'Member').toString(),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: ink,
                            ),
                          ),
                          Text(
                            '${u['email'] ?? ''} · ${u['role'] ?? 'STUDENT'}',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            children: [
                              AdminBadge(
                                label: st,
                                background: stColor.withValues(alpha: 0.14),
                                foreground: stColor,
                              ),
                              if (u['isWithdrawalFrozen'] == true)
                                const AdminBadge(label: 'Payout Frozen'),
                              if (u['isMarketplaceRestricted'] == true)
                                const AdminBadge(label: 'Mkt Restricted'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: () => _openUserGovernanceSheet(u),
                      child: const Text('Govern'),
                    ),
                  ],
                ),
              );
            }),
        ] else if (_subTab == 1) ...[
          if (admin.agencies.isEmpty)
            AdminCard(
              child: Text('No registered agencies found.', style: TextStyle(color: muted)),
            )
          else
            ...admin.agencies.map((ag) {
              final verified = ag['isVerified'] == true;
              return AdminCard(
                margin: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (ag['name'] ?? 'Agency').toString(),
                            style: TextStyle(fontWeight: FontWeight.w800, color: ink),
                          ),
                          Text(
                            '${ag['slug'] ?? ''} · Members: ${(ag['_count'] is Map ? ag['_count']['members'] : ag['memberCount']) ?? 0}',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    AdminBadge(
                      label: verified ? 'VERIFIED' : 'UNVERIFIED',
                      background: (verified ? Colors.green : Colors.orange)
                          .withValues(alpha: 0.15),
                      foreground: verified ? Colors.green.shade800 : Colors.orange.shade800,
                    ),
                    if (AdminService.canManageStaff(widget.actorRole)) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () async {
                          final err = await admin.verifyAgency(
                            (ag['id'] ?? '').toString(),
                            verified: !verified,
                          );
                          widget.onNotify(
                            err ?? (verified ? 'Agency verification removed.' : 'Agency verified.'),
                          );
                        },
                        child: Text(verified ? 'Unverify' : 'Verify'),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ] else if (_subTab == 2) ...[
          if (admin.universities.isEmpty)
            AdminCard(
              child: Text('No campuses returned.', style: TextStyle(color: muted)),
            )
          else
            ...admin.universities.map((uni) {
              final st = (uni['status'] ?? 'ACTIVE').toString();
              final doms = (uni['domains'] is List)
                  ? (uni['domains'] as List)
                      .whereType<Map<String, dynamic>>()
                      .map((d) => (d['domain'] ?? '').toString())
                      .where((d) => d.isNotEmpty)
                      .toList()
                  : const <String>[];
              return AdminCard(
                margin: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (uni['name'] ?? 'Campus').toString(),
                            style: TextStyle(fontWeight: FontWeight.w800, color: ink),
                          ),
                        ),
                        AdminBadge(label: st),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: doms.map((d) => AdminBadge(label: '@$d')).toList(),
                    ),
                    if (AdminService.canManageStaff(widget.actorRole)) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () async {
                              final nextSt = st == 'ACTIVE' ? 'RESTRICTED' : 'ACTIVE';
                              final reason = await showAdminReasonPrompt(
                                context,
                                title: 'Set Campus $nextSt',
                                hint: 'Provide campus governance reason...',
                              );
                              if (reason == null) return;
                              final err = await admin.updateUniversityStatus(
                                (uni['id'] ?? '').toString(),
                                status: nextSt,
                                reason: reason,
                              );
                              widget.onNotify(err ?? 'University set to $nextSt.');
                            },
                            child: Text(st == 'ACTIVE' ? 'Restrict' : 'Restore Active'),
                          ),
                          OutlinedButton(
                            onPressed: () async {
                              final dom = await showAdminReasonPrompt(
                                context,
                                title: 'Add Verified Email Domain',
                                hint: 'e.g. student.university.edu',
                                confirmLabel: 'Add Domain',
                              );
                              if (dom == null) return;
                              final err = await admin.addUniversityDomain(
                                (uni['id'] ?? '').toString(),
                                domain: dom,
                                isVerified: true,
                              );
                              widget.onNotify(err ?? 'Domain @$dom added.');
                            },
                            child: const Text('+ Add Domain'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
        ] else ...[
          AdminCard(
            margin: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['PENDING', 'APPROVED', 'REJECTED', 'EXPIRED', 'ALL']
                  .map(
                    (st) => ChoiceChip(
                      label: Text(st),
                      selected: _verificationStatusFilter == st,
                      onSelected: (_) {
                        setState(() => _verificationStatusFilter = st);
                        _reloadVerifications();
                      },
                    ),
                  )
                  .toList(),
            ),
          ),
          if (_loadingVerifications)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_verifications.isEmpty)
            AdminCard(
              child: Text(
                'No student ID verification submissions found for $_verificationStatusFilter.',
                style: TextStyle(color: muted),
              ),
            )
          else
            ..._verifications.map((item) {
              final user = item['user'] is Map<String, dynamic>
                  ? item['user'] as Map<String, dynamic>
                  : const <String, dynamic>{};
              final uni = user['university'] is Map<String, dynamic>
                  ? user['university'] as Map<String, dynamic>
                  : const <String, dynamic>{};
              final uid = (item['userId'] ?? user['id'] ?? '').toString();
              final st = (item['verificationStatus'] ?? 'PENDING').toString();
              final enroll = (item['enrollmentNumber'] ?? 'Not specified').toString();
              final frontUrl = (item['idCardFrontUrl'] ?? '').toString();
              final backUrl = (item['idCardBackUrl'] ?? '').toString();
              final ocrText = (item['idCardOcrText'] ?? '').toString();

              return AdminCard(
                margin: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (user['fullName'] ?? 'Student').toString(),
                                style: TextStyle(fontWeight: FontWeight.w800, color: ink),
                              ),
                              Text(
                                '${user['email'] ?? ''} · ${uni['name'] ?? 'Campus'}',
                                style: TextStyle(fontSize: 11.5, color: muted),
                              ),
                            ],
                          ),
                        ),
                        AdminBadge(label: st),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Enrollment: $enroll · ${item['branch'] ?? 'CSE'} Sem ${item['semester'] ?? 1}',
                      style: TextStyle(fontSize: 12, color: ink, fontWeight: FontWeight.w600),
                    ),
                    if (ocrText.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'OCR: $ocrText',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (frontUrl.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () => _openProtectedIdUrl(frontUrl),
                            icon: const Icon(Icons.badge_outlined, size: 15),
                            label: const Text('View Front ID'),
                          ),
                        if (backUrl.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () => _openProtectedIdUrl(backUrl),
                            icon: const Icon(Icons.flip_to_back_outlined, size: 15),
                            label: const Text('View Back ID'),
                          ),
                        FilledButton(
                          onPressed: () async {
                            final err = await admin.reviewStudentVerification(
                              userId: uid,
                              status: 'APPROVED',
                              notes: 'Verified via admin ID queue.',
                            );
                            widget.onNotify(err ?? 'Student ID approved.');
                            await _reloadVerifications();
                          },
                          child: const Text('Approve'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final reason = await showAdminReasonPrompt(
                              context,
                              title: 'Reject Student ID',
                              hint: 'Reason for rejection (blurry ID, domain mismatch...)',
                              confirmLabel: 'Reject ID',
                            );
                            if (reason == null) return;
                            final err = await admin.reviewStudentVerification(
                              userId: uid,
                              status: 'REJECTED',
                              notes: reason,
                            );
                            widget.onNotify(err ?? 'Student ID rejected.');
                            await _reloadVerifications();
                          },
                          child: const Text('Reject'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final err = await admin.reviewStudentVerification(
                              userId: uid,
                              status: 'EXPIRED',
                              notes: 'Marked expired by administrator.',
                            );
                            widget.onNotify(err ?? 'Verification marked EXPIRED.');
                            await _reloadVerifications();
                          },
                          child: const Text('Mark Expired'),
                        ),
                      ],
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
