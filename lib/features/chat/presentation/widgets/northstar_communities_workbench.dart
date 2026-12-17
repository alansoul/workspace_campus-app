// ============================================================================
// northstar_communities_workbench.dart
// Purpose: Community workbench UI for campus spaces, typed channels, role and
//          channel permission overrides, QR invites, moderation, forums, and threads.
// Role in app: Presentation widgets in the chat feature driven by `ChatService`
//              and `chat_models.dart`, delegating navigation back to parent
//              screens via `onOpenChannel`, `onOpenThread`, and `onClose`.
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';

/// Supported channel type identifiers when creating typed community channels.
const List<String> circleChannelTypes = [
  'TEXT',
  'ANNOUNCEMENT',
  'FORUM',
  'MEDIA',
  'VOICE',
  'STAGE',
  'EVENT',
  'RESOURCE',
];

/// Permission key-to-label pairs displayed in role editors and the override matrix.
const List<MapEntry<String, String>> circleMatrixPermissions = [
  MapEntry('VIEW_CHANNEL', 'View channel'),
  MapEntry('SEND_MESSAGES', 'Send messages'),
  MapEntry('CREATE_THREADS', 'Create threads & posts'),
  MapEntry('SEND_IN_THREADS', 'Reply in threads'),
  MapEntry('MANAGE_MESSAGES', 'Manage & pin messages'),
  MapEntry('MANAGE_CHANNELS', 'Manage channels'),
  MapEntry('MANAGE_ROLES', 'Manage roles'),
];

/// Maps a channel `type` string (case-insensitive) to its Material icon,
/// defaulting to a `#` tag icon for `TEXT` or unrecognized types.
IconData channelTypeIcon(String type) {
  switch (type.toUpperCase()) {
    case 'ANNOUNCEMENT':
      return Icons.campaign_rounded;
    case 'FORUM':
      return Icons.forum_rounded;
    case 'MEDIA':
      return Icons.photo_library_rounded;
    case 'VOICE':
      return Icons.volume_up_rounded;
    case 'STAGE':
      return Icons.podcasts_rounded;
    case 'EVENT':
      return Icons.event_rounded;
    case 'RESOURCE':
      return Icons.folder_rounded;
    default:
      return Icons.tag_rounded;
  }
}

/// Paints a deterministic 21x21 QR-style visual matrix derived from `value`.
class _InviteQrPainter extends CustomPainter {
  /// Invite payload string hashed to generate the matrix pattern.
  final String value;

  /// Creates a QR matrix painter for the given invite `value`.
  const _InviteQrPainter(this.value);

  /// Draws three 7x7 finder patterns and a hashed pseudo-random data grid.
  @override
  void paint(Canvas canvas, Size size) {
    const gridCount = 21;
    final cellW = size.width / gridCount;
    final paint = Paint()..color = const Color(0xFF0F172A);
    final grid = List<bool>.filled(gridCount * gridCount, false);

    // Helper that stamps a standard 7x7 QR finder square (border + 3x3 core).
    void drawFinder(int ox, int oy) {
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 7; x++) {
          final isBorder = x == 0 || x == 6 || y == 0 || y == 6;
          final isCore = x >= 2 && x <= 4 && y >= 2 && y <= 4;
          grid[(oy + y) * gridCount + (ox + x)] = isBorder || isCore;
        }
      }
    }

    // Stamp finder squares in the top-left, top-right, and bottom-left corners.
    drawFinder(0, 0);
    drawFinder(gridCount - 7, 0);
    drawFinder(0, gridCount - 7);

    // Seed an FNV-1a 32-bit hash from `value` so identical codes render identically.
    var seed = 0x811C9DC5;
    for (final code in value.codeUnits) {
      seed ^= code;
      seed = (seed * 0x01000193) & 0xFFFFFFFF;
    }

    // Fill all non-finder cells (skipping 8x8 quiet zones) via xorshift PRNG.
    for (var y = 0; y < gridCount; y++) {
      for (var x = 0; x < gridCount; x++) {
        final inTL = x < 8 && y < 8;
        final inTR = x >= gridCount - 8 && y < 8;
        final inBL = x < 8 && y >= gridCount - 8;
        if (inTL || inTR || inBL) continue;
        seed ^= (seed << 13) & 0xFFFFFFFF;
        seed ^= (seed >> 17);
        seed ^= (seed << 5) & 0xFFFFFFFF;
        grid[y * gridCount + x] = (seed & 1) == 1;
      }
    }

    // Render active cells with a slight 0.3px overlap to avoid hairline gaps.
    for (var i = 0; i < grid.length; i++) {
      if (!grid[i]) continue;
      final gx = i % gridCount;
      final gy = i ~/ gridCount;
      canvas.drawRect(
        Rect.fromLTWH(gx * cellW, gy * cellW, cellW + 0.3, cellW + 0.3),
        paint,
      );
    }
  }

  /// Repaints only when the underlying invite `value` string changes.
  @override
  bool shouldRepaint(covariant _InviteQrPainter oldDelegate) =>
      oldDelegate.value != value;
}

/// Interactive workbench widget for browsing and administering Campus Spaces.
///
/// Displays the community switcher strip alongside tabbed panels for channels,
/// roles and channel permission overrides, invites with QR previews, and members.
class NorthstarCommunitiesWorkbench extends StatefulWidget {
  /// Shared chat service holding community lists, details, and API actions.
  final ChatService chat;

  /// Optional signed-in user ID used to determine ownership and permissions.
  final String? currentUserId;

  /// Callback invoked when the user opens a channel from the Channels tab.
  final void Function(ChatChannelModel channel) onOpenChannel;

  /// Creates a `NorthstarCommunitiesWorkbench` bound to `chat`.
  const NorthstarCommunitiesWorkbench({
    super.key,
    required this.chat,
    this.currentUserId,
    required this.onOpenChannel,
  });

  /// Creates the mutable state managing tab and permission override selection.
  @override
  State<NorthstarCommunitiesWorkbench> createState() =>
      _NorthstarCommunitiesWorkbenchState();
}

/// State for `NorthstarCommunitiesWorkbench`, handling tab state and override edits.
class _NorthstarCommunitiesWorkbenchState
    extends State<NorthstarCommunitiesWorkbench> {
  /// Active detail tab index: 0=Channels, 1=Roles & Overrides, 2=Invites, 3=Members.
  int _tabIndex = 0;

  /// Currently selected channel ID in the Role Override & Conflict Matrix.
  String? _overrideChannelId;

  /// Currently selected role ID in the Role Override & Conflict Matrix.
  String? _overrideRoleId;

  /// Pending permission keys explicitly set to `ALLOW` for the active override.
  List<String> _overrideAllow = const [];

  /// Pending permission keys explicitly set to `DENY` for the active override.
  List<String> _overrideDeny = const [];

  /// Effective permissions preview fetched from the server for `_overrideChannelId`.
  EffectiveChannelPermissionsModel? _effectivePreview;

  /// Schedules the initial communities fetch after the first frame renders.
  @override
  void initState() {
    super.initState();
    // Defer notifyListeners-triggering network calls until after build completes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(widget.chat.fetchCommunities());
    });
  }

  /// Synchronizes the override matrix dropdowns and tri-state toggles with `detail`,
  /// then refreshes the server-computed effective permissions preview.
  void _syncOverrideSelection(CommunityDetailModel detail) {
    // Keep current channel if it still exists in `detail`; otherwise pick the first.
    final chId = (_overrideChannelId != null &&
            detail.channels.any((c) => c.id == _overrideChannelId))
        ? _overrideChannelId!
        : (detail.channels.isNotEmpty ? detail.channels.first.id : '');
    // Keep current role if valid; otherwise fall back to the default or first role.
    final roleId = (_overrideRoleId != null &&
            detail.roles.any((r) => r.id == _overrideRoleId))
        ? _overrideRoleId!
        : (detail.roles
                .where((r) => r.isDefault)
                .firstOrNull
                ?.id ??
            (detail.roles.isNotEmpty ? detail.roles.first.id : ''));
    if (chId.isEmpty || roleId.isEmpty) return;

    final ch = detail.channels.where((c) => c.id == chId).firstOrNull;
    final ov = ch?.roleOverrides.where((o) => o.roleId == roleId).firstOrNull;

    setState(() {
      _overrideChannelId = chId;
      _overrideRoleId = roleId;
      _overrideAllow = ov?.allow ?? const [];
      _overrideDeny = ov?.deny ?? const [];
    });

    // Fetch live effective permissions for this channel, guarding against disposal.
    unawaited(
      widget.chat.fetchEffectivePermissions(chId).then((res) {
        if (!mounted || res == null) return;
        setState(() => _effectivePreview = res);
      }),
    );
  }

  /// Updates the tri-state override (`ALLOW`, `DENY`, or `INHERIT`) for `perm`.
  void _setTriState(String perm, String state) {
    final allow = _overrideAllow.where((p) => p != perm).toList();
    final deny = _overrideDeny.where((p) => p != perm).toList();
    if (state == 'ALLOW') allow.add(perm);
    if (state == 'DENY') deny.add(perm);
    setState(() {
      _overrideAllow = allow;
      _overrideDeny = deny;
    });
  }

  /// Builds the responsive community header, horizontal switcher, and active tab view.
  @override
  Widget build(BuildContext context) {
    final detail = widget.chat.selectedCommunity;
    // Initialize override dropdown selections once a community detail loads.
    if (detail != null &&
        (_overrideChannelId == null || _overrideRoleId == null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncOverrideSelection(detail);
      });
    }

    // Derive role-based UI capabilities from ownership and resolved permissions.
    final effectiveUserId = widget.currentUserId ?? widget.chat.circleMe?.userId;
    final isOwnerOrAdmin = detail != null &&
        (detail.ownerId == effectiveUserId ||
            (detail.myPermissions?.isAdmin ?? false));
    final canManageChannels = isOwnerOrAdmin ||
        (detail?.myPermissions?.canManageChannels ?? false);
    final canManageRoles = isOwnerOrAdmin ||
        (detail?.myPermissions?.canManageRoles ?? false);
    final canModerate = isOwnerOrAdmin ||
        (detail?.myPermissions?.canModerateMembers ?? false);
    final canManageInvites = isOwnerOrAdmin ||
        (detail?.myPermissions?.permissions.contains('MANAGE_INVITES') ?? false);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Top header bar: uses Wrap so title and action buttons reflow cleanly on narrow screens.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Campus Spaces & Communities',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMain(context),
                  ),
                ),
                Text(
                  'Categorized typed channels, role override conflicts, invites & moderation',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted(context),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openJoinCodeDialog(context),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                  label: const Text('Join Invite Code'),
                ),
                FilledButton.icon(
                  onPressed: () => _openCreateCommunityDialog(context),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('New Community'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Loading, empty-state, or populated horizontal community switcher.
        if (widget.chat.isLoadingCommunities && widget.chat.communities.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          )
        else if (widget.chat.communities.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: const Text(
              'No communities yet. Create a campus server or join using an invite code.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          )
        else ...[
          // Horizontal carousel of available communities.
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.chat.communities.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, idx) {
                final comm = widget.chat.communities[idx];
                final isSelected = detail?.id == comm.id;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    // Clear stale override IDs so the newly selected community resyncs.
                    setState(() {
                      _overrideChannelId = null;
                      _overrideRoleId = null;
                    });
                    unawaited(widget.chat.selectCommunity(comm.id));
                  },
                  child: Container(
                    width: 220,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primaryContainer
                          : AppColors.card(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.accentEmerald
                            : AppColors.cardBorder(context),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                comm.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentEmerald.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                comm.visibility == 'CAMPUS_ONLY'
                                    ? 'Campus'
                                    : comm.visibility,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accentEmerald,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${comm.memberCount} members · ${comm.channelCount} ch',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted(context),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (!comm.isMember)
                              GestureDetector(
                                onTap: () => unawaited(widget.chat.joinCommunity(comm.id)),
                                child: const Text(
                                  'Join',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.accentEmerald,
                                  ),
                                ),
                              )
                            else
                              const Text(
                                'Joined',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.success,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          // Selected community detail workbench card.
          if (detail != null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.card(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.cardBorder(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Community title, description, and Join/Leave action (owners cannot leave).
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              detail.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (detail.description != null)
                              Text(
                                detail.description!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted(context),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (!detail.isMember)
                        FilledButton(
                          onPressed: () =>
                              unawaited(widget.chat.joinCommunity(detail.id)),
                          child: const Text('Join Space'),
                        )
                      else if (detail.ownerId != widget.currentUserId)
                        TextButton.icon(
                          onPressed: () =>
                              unawaited(widget.chat.leaveCommunity(detail.id)),
                          icon: const Icon(Icons.logout_rounded, size: 16),
                          label: const Text('Leave'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Horizontally scrollable section tabs.
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _tabChip(0, 'Channels (${detail.channels.length})'),
                        const SizedBox(width: 8),
                        _tabChip(1, 'Roles & Overrides'),
                        const SizedBox(width: 8),
                        _tabChip(2, 'Invites & QR'),
                        const SizedBox(width: 8),
                        _tabChip(3, 'Members (${detail.members.length})'),
                      ],
                    ),
                  ),
                  const Divider(height: 24),
                  // Render the active sub-panel based on `_tabIndex`.
                  if (_tabIndex == 0)
                    _buildChannelsTab(context, detail, canManageChannels)
                  else if (_tabIndex == 1)
                    _buildRolesTab(context, detail, canManageRoles)
                  else if (_tabIndex == 2)
                    _buildInvitesTab(context, detail, canManageInvites)
                  else
                    _buildMembersTab(context, detail, canModerate, canManageRoles),
                ],
              ),
            ),
        ],
      ],
    );
  }

  /// Renders a selectable chip for switching to tab `idx`.
  Widget _tabChip(int idx, String label) {
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      selected: _tabIndex == idx,
      onSelected: (_) => setState(() => _tabIndex = idx),
    );
  }

  /// Builds the Channels tab, grouping typed channels by category with an
  /// uncategorized fallback section.
  Widget _buildChannelsTab(
    BuildContext context,
    CommunityDetailModel detail,
    bool canManageChannels,
  ) {
    // Partition channels into category buckets and an uncategorized list.
    final grouped = <String, List<ChatChannelModel>>{};
    final uncategorized = <ChatChannelModel>[];
    for (final ch in detail.channels) {
      if (ch.categoryId != null && ch.categoryId!.isNotEmpty) {
        grouped.putIfAbsent(ch.categoryId!, () => []).add(ch);
      } else {
        uncategorized.add(ch);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canManageChannels)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _openAddCategoryDialog(context, detail),
                icon: const Icon(Icons.create_new_folder_outlined, size: 16),
                label: const Text('Add Category'),
              ),
              FilledButton.icon(
                onPressed: () => _openAddTypedChannelDialog(context, detail),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Add Typed Channel'),
              ),
            ],
          ),
        if (canManageChannels) const SizedBox(height: 12),
        // Render each category header followed by its assigned channels.
        for (final cat in detail.categories) ...[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text(
              cat.name.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.textMuted(context),
              ),
            ),
          ),
          for (final ch in grouped[cat.id] ?? const <ChatChannelModel>[])
            _channelRow(context, detail, ch, canManageChannels),
        ],
        // Render any channels that do not belong to a category.
        if (uncategorized.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              'CHANNELS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.textMuted(context),
              ),
            ),
          ),
          for (final ch in uncategorized)
            _channelRow(context, detail, ch, canManageChannels),
        ],
      ],
    );
  }

  /// Renders a single channel row with type badge, lock/slow-mode indicators,
  /// optional settings trigger, and an Open action.
  Widget _channelRow(
    BuildContext context,
    CommunityDetailModel detail,
    ChatChannelModel ch,
    bool canManageChannels,
  ) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => widget.onOpenChannel(ch),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Row(
            children: [
              Icon(channelTypeIcon(ch.type), size: 18, color: AppColors.accentEmerald),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          ch.name,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            ch.type,
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (ch.isLocked)
                          const Icon(Icons.lock_rounded, size: 14, color: AppColors.error),
                        if (ch.slowModeSeconds > 0)
                          Text(
                            '${ch.slowModeSeconds}s',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.warning,
                            ),
                          ),
                      ],
                    ),
                    if (ch.topic != null)
                      Text(
                        ch.topic!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: AppColors.textMuted(context)),
                      ),
                  ],
                ),
              ),
              if (canManageChannels)
                IconButton(
                  tooltip: 'Channel settings',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  onPressed: () => _openChannelSettingsDialog(context, detail, ch),
                ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onPressed: () => widget.onOpenChannel(ch),
                child: const Text('Open'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the Roles & Overrides tab, listing community roles and the
  /// per-channel tri-state (`ALLOW` / `INHERIT` / `DENY`) override matrix.
  Widget _buildRolesTab(
    BuildContext context,
    CommunityDetailModel detail,
    bool canManageRoles,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canManageRoles)
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => _openCreateRoleDialog(context, detail),
              icon: const Icon(Icons.shield_outlined, size: 16),
              label: const Text('New Role'),
            ),
          ),
        // Role list with summary permission preview and edit action.
        for (final role in detail.roles)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.cardBorder(context)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          role.name,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                        Text(
                          role.permissions.take(5).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: AppColors.textMuted(context)),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${role.permissions.length} perms',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  if (canManageRoles) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Edit role permissions',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      onPressed: () => _openEditRoleDialog(context, detail, role),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        const Text(
          'Channel Override & Conflict Matrix',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (detail.channels.isNotEmpty && detail.roles.isNotEmpty) ...[
          // Target channel and role selectors; changing either reloads overrides.
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              DropdownButton<String>(
                value: detail.channels.any((c) => c.id == _overrideChannelId)
                    ? _overrideChannelId
                    : detail.channels.first.id,
                items: detail.channels
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.id,
                        child: Text('#${c.name}'),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val == null) return;
                  setState(() => _overrideChannelId = val);
                  _syncOverrideSelection(detail);
                },
              ),
              DropdownButton<String>(
                value: detail.roles.any((r) => r.id == _overrideRoleId)
                    ? _overrideRoleId
                    : detail.roles.first.id,
                items: detail.roles
                    .map(
                      (r) => DropdownMenuItem(
                        value: r.id,
                        child: Text(r.name),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val == null) return;
                  setState(() => _overrideRoleId = val);
                  _syncOverrideSelection(detail);
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Tri-state toggle rows for every permission in `circleMatrixPermissions`.
          for (final entry in circleMatrixPermissions)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(entry.value, style: const TextStyle(fontSize: 12.5)),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'ALLOW', label: Text('Allow', style: TextStyle(fontSize: 10))),
                        ButtonSegment(value: 'INHERIT', label: Text('Inherit', style: TextStyle(fontSize: 10))),
                        ButtonSegment(value: 'DENY', label: Text('Deny', style: TextStyle(fontSize: 10))),
                      ],
                      selected: {
                        if (_overrideAllow.contains(entry.key))
                          'ALLOW'
                        else if (_overrideDeny.contains(entry.key))
                          'DENY'
                        else
                          'INHERIT',
                      },
                      // Read-only when the user lacks role management permission.
                      onSelectionChanged: canManageRoles
                          ? (s) => _setTriState(entry.key, s.first)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          if (_effectivePreview != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Effective access: View ${_effectivePreview!.canView ? "Yes" : "No"} · Send ${_effectivePreview!.canSend ? "Yes" : "No"} · Overrides applied: ${_effectivePreview!.appliedOverrideRoleIds.length}',
                style: TextStyle(fontSize: 11.5, color: AppColors.textMuted(context)),
              ),
            ),
          if (canManageRoles)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton(
                onPressed: () {
                  final chId = _overrideChannelId;
                  final rId = _overrideRoleId;
                  if (chId == null || rId == null) return;
                  final messenger = ScaffoldMessenger.of(context);
                  // Persist override and surface any backend error via SnackBar.
                  unawaited(
                    widget.chat
                        .upsertChannelOverride(
                          communityId: detail.id,
                          channelId: chId,
                          roleId: rId,
                          allow: _overrideAllow,
                          deny: _overrideDeny,
                        )
                        .then((err) {
                      if (!mounted) return;
                      if (err != null) {
                        messenger.showSnackBar(SnackBar(content: Text(err)));
                      } else {
                        _syncOverrideSelection(widget.chat.selectedCommunity ?? detail);
                      }
                    }),
                  );
                },
                child: const Text('Save Override'),
              ),
            ),
        ],
      ],
    );
  }

  /// Builds the Invites & QR tab for generating, copying, and revoking invites.
  Widget _buildInvitesTab(
    BuildContext context,
    CommunityDetailModel detail,
    bool canManageInvites,
  ) {
    // Gate invite management UI when the member has no invite permissions.
    if (!canManageInvites) {
      return const Text(
        'Only moderators or owners with invite permission can generate or revoke invites.',
        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FilledButton.icon(
          onPressed: () => unawaited(widget.chat.createInvite(detail.id)),
          icon: const Icon(Icons.qr_code_rounded, size: 16),
          label: const Text('Generate Invite & QR'),
        ),
        const SizedBox(height: 12),
        if (widget.chat.communityInvites.isEmpty)
          const Text(
            'No active invites yet.',
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          )
        else
          for (final inv in widget.chat.communityInvites)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cardBorder(context)),
              ),
              child: Row(
                children: [
                  // Render custom-painted QR preview on a crisp white backing.
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.cardBorder(context)),
                    ),
                    child: CustomPaint(
                      size: const Size(64, 64),
                      painter: _InviteQrPainter('NORTHSTAR:${inv.code}'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          inv.code,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.accentEmerald,
                          ),
                        ),
                        Text(
                          'Uses: ${inv.useCount}${inv.maxUses != null ? " / ${inv.maxUses}" : ""}',
                          style: TextStyle(fontSize: 11.5, color: AppColors.textMuted(context)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy invite code',
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: inv.code));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Invite code copied')),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Revoke invite',
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                    onPressed: () =>
                        unawaited(widget.chat.revokeInvite(detail.id, inv.id)),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  /// Builds the Members tab showing member roles, role assignment, and moderation actions.
  Widget _buildMembersTab(
    BuildContext context,
    CommunityDetailModel detail,
    bool canModerate,
    bool canManageRoles,
  ) {
    return Column(
      children: [
        for (final member in detail.members)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppColors.primaryContainer,
                  child: Text(
                    // Fall back to 'P' when displayName is empty.
                    member.displayName.isNotEmpty
                        ? member.displayName[0].toUpperCase()
                        : 'P',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        member.userId == detail.ownerId ? 'Community Owner' : 'Member',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted(context)),
                      ),
                      // Resolve assigned role IDs against `detail.roles`, skipping unknown IDs.
                      if (member.roleIds.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: member.roleIds
                              .map(
                                (rid) => detail.roles
                                    .where((r) => r.id == rid)
                                    .firstOrNull,
                              )
                              .whereType<CommunityRoleModel>()
                              .map(
                                (role) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    role.name,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                // Show role assignment and moderation controls (never moderate the owner).
                if (canManageRoles || (canModerate && member.userId != detail.ownerId))
                  Wrap(
                    spacing: 2,
                    children: [
                      if (canManageRoles && detail.roles.isNotEmpty)
                        IconButton(
                          tooltip: 'Assign roles',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.badge_outlined, size: 18),
                          onPressed: () =>
                              _openAssignMemberRolesDialog(context, detail, member),
                        ),
                      if (canModerate && member.userId != detail.ownerId) ...[
                        IconButton(
                          tooltip: 'Mute 10m',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.mic_off_rounded, size: 18, color: AppColors.warning),
                          onPressed: () => unawaited(
                            widget.chat.muteMember(detail.id, member.userId, 10),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Kick member',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.person_remove_outlined, size: 18),
                          onPressed: () => unawaited(
                            widget.chat.kickMember(detail.id, member.userId),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Ban member',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.block_rounded, size: 18, color: AppColors.error),
                          onPressed: () => unawaited(
                            widget.chat.banMember(detail.id, member.userId),
                          ),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }

  /// Opens a modal dialog to create a new campus community with name,
  /// description, and visibility (`CAMPUS_ONLY`, `PUBLIC`, or `PRIVATE`).
  void _openCreateCommunityDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var visibility = 'CAMPUS_ONLY';
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Create Campus Community'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Community name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: visibility,
                decoration: const InputDecoration(labelText: 'Visibility'),
                items: const [
                  DropdownMenuItem(value: 'CAMPUS_ONLY', child: Text('Campus Only')),
                  DropdownMenuItem(value: 'PUBLIC', child: Text('Public')),
                  DropdownMenuItem(value: 'PRIVATE', child: Text('Private')),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => visibility = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                // Ignore blank community names before closing the dialog.
                final n = nameCtrl.text.trim();
                if (n.isEmpty) return;
                Navigator.of(ctx).pop();
                unawaited(
                  widget.chat.createCommunity(
                    name: n,
                    description: descCtrl.text.trim(),
                    visibility: visibility,
                  ),
                );
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }

  /// Opens a modal dialog prompting for an invite code to join a community.
  void _openJoinCodeDialog(BuildContext context) {
    final codeCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Join Community by Invite Code'),
        content: TextField(
          controller: codeCtrl,
          decoration: const InputDecoration(
            labelText: 'Invite Code',
            hintText: 'e.g. NSAI2026',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              // Trim whitespace and skip submission when no code was entered.
              final code = codeCtrl.text.trim();
              if (code.isEmpty) return;
              Navigator.of(ctx).pop();
              unawaited(widget.chat.joinByInviteCode(code));
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }

  /// Opens a modal dialog to create a channel category inside `detail`.
  void _openAddCategoryDialog(BuildContext context, CommunityDetailModel detail) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Category'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Category name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              Navigator.of(ctx).pop();
              unawaited(widget.chat.createCategory(detail.id, name));
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  /// Opens a modal dialog to create a typed channel with optional topic,
  /// category assignment, slow-mode cooldown, and private visibility toggle.
  void _openAddTypedChannelDialog(BuildContext context, CommunityDetailModel detail) {
    final nameCtrl = TextEditingController();
    final topicCtrl = TextEditingController();
    var selectedType = 'TEXT';
    var slowMode = 0;
    var isPrivate = false;
    // Default to the first category if any exist; null places it under CHANNELS.
    String? categoryId = detail.categories.isNotEmpty
        ? detail.categories.first.id
        : null;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Create Typed Channel'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Channel name'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: topicCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Topic (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'Channel type'),
                  items: circleChannelTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedType = v);
                  },
                ),
                if (detail.categories.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: categoryId,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('No category'),
                      ),
                      ...detail.categories.map(
                        (cat) => DropdownMenuItem<String?>(
                          value: cat.id,
                          child: Text(cat.name),
                        ),
                      ),
                    ],
                    onChanged: (v) => setDlg(() => categoryId = v),
                  ),
                ],
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: slowMode,
                  decoration: const InputDecoration(labelText: 'Slow mode'),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Off')),
                    DropdownMenuItem(value: 5, child: Text('5 seconds')),
                    DropdownMenuItem(value: 15, child: Text('15 seconds')),
                    DropdownMenuItem(value: 30, child: Text('30 seconds')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => slowMode = v);
                  },
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Private channel', style: TextStyle(fontSize: 13)),
                  subtitle: const Text(
                    'Only selected roles can access',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: isPrivate,
                  onChanged: (v) => setDlg(() => isPrivate = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                Navigator.of(ctx).pop();
                // Convert blank topic input to null so no empty topic is stored.
                unawaited(
                  widget.chat.createCommunityChannel(
                    communityId: detail.id,
                    name: name,
                    topic: topicCtrl.text.trim().isEmpty
                        ? null
                        : topicCtrl.text.trim(),
                    type: selectedType,
                    categoryId: categoryId,
                    isPrivate: isPrivate,
                    slowModeSeconds: slowMode,
                  ),
                );
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }

  /// Opens a modal dialog to configure slow mode and lock status for channel `ch`.
  void _openChannelSettingsDialog(
    BuildContext context,
    CommunityDetailModel detail,
    ChatChannelModel ch,
  ) {
    var slow = ch.slowModeSeconds;
    var locked = ch.isLocked;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Settings · #${ch.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: slow,
                decoration: const InputDecoration(labelText: 'Slow mode interval'),
                items: const [
                  DropdownMenuItem(value: 0, child: Text('Off')),
                  DropdownMenuItem(value: 5, child: Text('5s')),
                  DropdownMenuItem(value: 15, child: Text('15s')),
                  DropdownMenuItem(value: 30, child: Text('30s')),
                  DropdownMenuItem(value: 60, child: Text('60s')),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => slow = v);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Lock channel'),
                value: locked,
                onChanged: (val) => setDlg(() => locked = val),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                unawaited(
                  widget.chat.updateChannelSettings(
                    channelId: ch.id,
                    communityId: detail.id,
                    slowModeSeconds: slow,
                    isLocked: locked,
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  /// Opens a modal dialog to create a new role with initial base permissions.
  void _openCreateRoleDialog(BuildContext context, CommunityDetailModel detail) {
    final nameCtrl = TextEditingController();
    // Pre-select standard member participation permissions for new roles.
    final selectedPerms = <String>{'VIEW_CHANNEL', 'SEND_MESSAGES', 'CREATE_THREADS', 'SEND_IN_THREADS'};
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Create Community Role'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Role name'),
                ),
                const SizedBox(height: 10),
                for (final entry in circleMatrixPermissions)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.value, style: const TextStyle(fontSize: 13)),
                    value: selectedPerms.contains(entry.key),
                    onChanged: (checked) => setDlg(() {
                      if (checked == true) {
                        selectedPerms.add(entry.key);
                      } else {
                        selectedPerms.remove(entry.key);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final n = nameCtrl.text.trim();
                if (n.isEmpty) return;
                Navigator.of(ctx).pop();
                unawaited(
                  widget.chat.createCommunityRole(
                    communityId: detail.id,
                    name: n,
                    permissions: selectedPerms.toList(),
                  ),
                );
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }

  /// Opens a modal dialog to rename `role` and edit its full permission set,
  /// including moderation, invite management, and administrator privileges.
  void _openEditRoleDialog(
    BuildContext context,
    CommunityDetailModel detail,
    CommunityRoleModel role,
  ) {
    final nameCtrl = TextEditingController(text: role.name);
    final selectedPerms = role.permissions.toSet();
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Edit Role: ${role.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Role name'),
                ),
                const SizedBox(height: 10),
                // Include global governance flags alongside channel matrix permissions.
                for (final entry in const [
                  ...circleMatrixPermissions,
                  MapEntry('MODERATE_MEMBERS', 'Moderate members'),
                  MapEntry('MANAGE_INVITES', 'Manage invites'),
                  MapEntry('ADMINISTRATOR', 'Full administrator'),
                ])
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.value, style: const TextStyle(fontSize: 13)),
                    value: selectedPerms.contains(entry.key),
                    onChanged: (checked) => setDlg(() {
                      if (checked == true) {
                        selectedPerms.add(entry.key);
                      } else {
                        selectedPerms.remove(entry.key);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final n = nameCtrl.text.trim();
                if (n.isEmpty) return;
                Navigator.of(ctx).pop();
                unawaited(
                  widget.chat.updateCommunityRole(
                    communityId: detail.id,
                    roleId: role.id,
                    name: n,
                    permissions: selectedPerms.toList(),
                  ),
                );
              },
              child: const Text('Save Role'),
            ),
          ],
        ),
      ),
    );
  }

  /// Opens a modal dialog to toggle community roles assigned to `member`.
  void _openAssignMemberRolesDialog(
    BuildContext context,
    CommunityDetailModel detail,
    CommunityMemberModel member,
  ) {
    final selectedRoleIds = member.roleIds.toSet();
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Roles for ${member.displayName}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final role in detail.roles)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(role.name, style: const TextStyle(fontSize: 13)),
                    value: selectedRoleIds.contains(role.id),
                    onChanged: (checked) => setDlg(() {
                      if (checked == true) {
                        selectedRoleIds.add(role.id);
                      } else {
                        selectedRoleIds.remove(role.id);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                unawaited(
                  widget.chat.assignCommunityMemberRoles(
                    communityId: detail.id,
                    userId: member.userId,
                    roleIds: selectedRoleIds.toList(),
                  ),
                );
              },
              child: const Text('Save Roles'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Forum-style channel body displaying tagged discussion topics and a composer dialog.
class ForumChannelBody extends StatefulWidget {
  /// Shared chat service providing `forumPosts`, loading state, and topic creation.
  final ChatService chat;

  /// Forum channel currently open.
  final ChatChannelModel channel;

  /// Callback invoked when the user opens a post's underlying discussion thread.
  final void Function(ChatThreadModel thread) onOpenThread;

  /// Creates a `ForumChannelBody` for `channel`.
  const ForumChannelBody({
    super.key,
    required this.chat,
    required this.channel,
    required this.onOpenThread,
  });

  /// Creates the mutable state tracking the active tag filter chip.
  @override
  State<ForumChannelBody> createState() => _ForumChannelBodyState();
}

/// State for `ForumChannelBody`, managing tag filter selection.
class _ForumChannelBodyState extends State<ForumChannelBody> {
  /// Currently selected tag filter; null shows posts across all tags.
  String? _selectedTag;

  /// Builds the forum header, tag filter chip strip, and filtered topic cards.
  @override
  Widget build(BuildContext context) {
    // Collect unique tags across all loaded posts and apply active tag filter.
    final posts = widget.chat.forumPosts;
    final tags = <String>{
      for (final p in posts) ...p.tags,
    }.toList();
    final filtered = _selectedTag == null
        ? posts
        : posts.where((p) => p.tags.contains(_selectedTag)).toList();

    return Column(
      children: [
        // Top forum header with "New Topic" action.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Forum Topics',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openNewPostDialog(context),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('New Topic'),
              ),
            ],
          ),
        ),
        // Horizontal tag filter bar shown only when posts define at least one tag.
        if (tags.isNotEmpty)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _selectedTag == null,
                    onSelected: (_) => setState(() => _selectedTag = null),
                  ),
                ),
                for (final t in tags)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('#$t'),
                      selected: _selectedTag == t,
                      // Tapping the active tag again clears the filter back to All.
                      onSelected: (_) => setState(
                        () => _selectedTag = _selectedTag == t ? null : t,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        // Topic list region handling loading, empty, and populated states.
        Expanded(
          child: widget.chat.isLoadingForum
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'No forum topics yet. Start a structured discussion!',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final post = filtered[idx];
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.card(context),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.cardBorder(context)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (post.isPinned)
                                    const Padding(
                                      padding: EdgeInsets.only(right: 6),
                                      child: Icon(Icons.push_pin_rounded, size: 14, color: AppColors.warning),
                                    ),
                                  if (post.isLocked)
                                    const Padding(
                                      padding: EdgeInsets.only(right: 6),
                                      child: Icon(Icons.lock_rounded, size: 14, color: AppColors.error),
                                    ),
                                  Expanded(
                                    child: Text(
                                      post.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                post.content,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'by ${post.authorName}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Construct a lightweight thread handle when `threadId` is linked.
                                  if (post.threadId != null)
                                    TextButton.icon(
                                      onPressed: () => widget.onOpenThread(
                                        ChatThreadModel(
                                          id: post.threadId!,
                                          channelId: post.channelId,
                                          title: post.title,
                                          isLocked: post.isLocked,
                                        ),
                                      ),
                                      icon: const Icon(Icons.forum_outlined, size: 16),
                                      label: const Text('Open Discussion'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  /// Opens a modal dialog to publish a new forum topic with title, body, and tags.
  void _openNewPostDialog(BuildContext context) {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    final tagsCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Forum Topic'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: contentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Body'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: tagsCtrl,
                decoration: const InputDecoration(labelText: 'Tags (comma-separated)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final title = titleCtrl.text.trim();
              final body = contentCtrl.text.trim();
              // Require both a non-empty title and body before publishing.
              if (title.isEmpty || body.isEmpty) return;
              final tags = tagsCtrl.text
                  .split(',')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              Navigator.of(ctx).pop();
              unawaited(
                widget.chat.createForumPost(
                  channelId: widget.channel.id,
                  title: title,
                  content: body,
                  tags: tags,
                ),
              );
            },
            child: const Text('Publish'),
          ),
        ],
      ),
    );
  }
}

/// Side/drawer panel displaying messages inside a thread, moderator lock toggle,
/// and an inline reply composer.
class ThreadDrawerPanel extends StatefulWidget {
  /// Shared chat service providing `activeThread`, `threadMessages`, and send/lock actions.
  final ChatService chat;

  /// Initial thread model passed when opening the panel.
  final ChatThreadModel thread;

  /// Callback invoked when the user closes the thread drawer.
  final VoidCallback onClose;

  /// Creates a `ThreadDrawerPanel` for `thread`.
  const ThreadDrawerPanel({
    super.key,
    required this.chat,
    required this.thread,
    required this.onClose,
  });

  /// Creates the mutable state holding the reply text controller.
  @override
  State<ThreadDrawerPanel> createState() => _ThreadDrawerPanelState();
}

/// State for `ThreadDrawerPanel`, managing the reply input lifecycle.
class _ThreadDrawerPanelState extends State<ThreadDrawerPanel> {
  /// Text controller for the thread reply composer input.
  final TextEditingController _replyCtrl = TextEditingController();

  /// Disposes `_replyCtrl` when the panel is removed from the widget tree.
  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  /// Builds the thread header, scrollable reply list, and lock-aware reply box.
  @override
  Widget build(BuildContext context) {
    // Prefer live `activeThread` state so lock/title updates appear immediately.
    final active = widget.chat.activeThread ?? widget.thread;
    final canMod = (widget.chat.currentChannelPermissions?.isOwner ?? false) ||
        (widget.chat.currentChannelPermissions?.isAdmin ?? false) ||
        (widget.chat.currentChannelPermissions?.canModerateThreads ?? false);

    return Material(
      color: AppColors.card(context),
      child: Column(
        children: [
          // Panel header with lock status icon, title, moderator toggle, and close button.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.cardBorder(context)),
              ),
            ),
            child: Row(
              children: [
                if (active.isLocked)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.lock_rounded, size: 16, color: AppColors.error),
                  ),
                Expanded(
                  child: Text(
                    active.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
                if (canMod)
                  IconButton(
                    tooltip: active.isLocked ? 'Unlock thread' : 'Lock thread',
                    icon: Icon(
                      active.isLocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                      size: 18,
                    ),
                    onPressed: () => unawaited(widget.chat.toggleThreadLock(active)),
                  ),
                IconButton(
                  tooltip: 'Close thread',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          // Thread reply list handling loading, empty, and message bubble states.
          Expanded(
            child: widget.chat.isLoadingThreadMessages
                ? const Center(child: CircularProgressIndicator())
                : widget.chat.threadMessages.isEmpty
                    ? const Center(
                        child: Text(
                          'No replies yet in this thread.',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: widget.chat.threadMessages.length,
                        itemBuilder: (context, idx) {
                          final msg = widget.chat.threadMessages[idx];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.inputFill,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  msg.sender.fullName,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.accentEmerald,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(msg.content, style: const TextStyle(fontSize: 13)),
                              ],
                            ),
                          );
                        },
                      ),
          ),
          // Bottom reply bar: replaced by a lock notice when moderators lock the thread.
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.cardBorder(context))),
            ),
            child: active.isLocked
                ? const Text(
                    'This thread is locked by moderators.',
                    style: TextStyle(color: AppColors.error, fontSize: 12, fontWeight: FontWeight.w600),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _replyCtrl,
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText: 'Reply in thread...',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: () {
                          final text = _replyCtrl.text.trim();
                          if (text.isEmpty) return;
                          _replyCtrl.clear();
                          unawaited(widget.chat.sendThreadMessage(active.id, text));
                        },
                        icon: const Icon(Icons.send_rounded, size: 18),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
