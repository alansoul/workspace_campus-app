import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';
import 'calls_and_status_widgets.dart';
import 'rich_media_sheets.dart';

Color circleStatusColor(String status) {
  switch (status.toUpperCase()) {
    case 'ONLINE':
      return AppColors.success;
    case 'IDLE':
      return AppColors.warning;
    case 'DND':
      return AppColors.error;
    case 'FOCUS':
    case 'IN_CALL':
    case 'IN_MEETING':
      return AppColors.accentEmerald;
    default:
      return AppColors.textSecondary;
  }
}

String circleStatusLabel(String status) {
  switch (status.toUpperCase()) {
    case 'ONLINE':
      return 'Online';
    case 'IDLE':
      return 'Idle';
    case 'DND':
      return 'Do Not Disturb';
    case 'INVISIBLE':
      return 'Invisible';
    case 'FOCUS':
      return 'Focus Mode';
    default:
      return 'Offline';
  }
}

class CirclePresenceChip extends StatelessWidget {
  final String status;
  final String? customText;
  final VoidCallback onTap;

  const CirclePresenceChip({
    super.key,
    required this.status,
    this.customText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dotColor = circleStatusColor(status);
    final label = (customText != null && customText!.trim().isNotEmpty)
        ? customText!.trim()
        : circleStatusLabel(status);

    return Semantics(
      button: true,
      label: 'Presence status: $label',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.pastelPeriwinkle(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.cardBorder(context)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMain(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CircleDiscoverPanel extends StatefulWidget {
  final ChatService chat;
  final VoidCallback onOpenedConversation;

  const CircleDiscoverPanel({
    super.key,
    required this.chat,
    required this.onOpenedConversation,
  });

  @override
  State<CircleDiscoverPanel> createState() => _CircleDiscoverPanelState();
}

class _CircleDiscoverPanelState extends State<CircleDiscoverPanel> {
  final _queryCtrl = TextEditingController();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runSearch(''));
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    if (!mounted) return;
    setState(() => _loading = true);
    await widget.chat.searchUsers(query);
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final users = widget.chat.directoryUsers;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Discover Peers',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Find campus teammates and start direct conversations.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textMuted(context)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _queryCtrl,
          onSubmitted: _runSearch,
          decoration: InputDecoration(
            hintText: 'Search by name or @username...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: IconButton(
              tooltip: 'Search directory',
              icon: const Icon(Icons.arrow_forward_rounded),
              onPressed: () => _runSearch(_queryCtrl.text),
            ),
            filled: true,
            fillColor: AppColors.card(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.cardBorder(context)),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (users.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Text(
              'No matching peers found right now.',
              style: TextStyle(color: AppColors.textMuted(context)),
            ),
          )
        else
          ...users.map((peer) {
            return Container(
              key: ValueKey('peer-${peer.id}'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.card(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.cardBorder(context)),
              ),
              child: Row(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.primaryContainer,
                        child: Text(
                          peer.fullName.isNotEmpty
                              ? peer.fullName[0].toUpperCase()
                              : 'P',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: circleStatusColor(peer.presenceStatus),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.card(context),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          peer.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          peer.username.isNotEmpty
                              ? '@${peer.username}'
                              : 'Campus peer',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Send location to ${peer.fullName}',
                    onPressed: () {
                      showLocationShareSheet(
                        context: context,
                        chat: widget.chat,
                        preselectedUsers: [peer],
                      );
                    },
                    icon: const Icon(
                      Icons.location_on_outlined,
                      color: Color(0xFF059669),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final err = await widget.chat.blockUser(peer.id);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(err ?? 'Blocked ${peer.fullName}'),
                        ),
                      );
                    },
                    child: const Text(
                      'Block',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () async {
                      final err = await widget.chat.startDirectChat(
                        '',
                        targetUserId: peer.id,
                      );
                      if (!context.mounted) return;
                      if (err == null) {
                        widget.onOpenedConversation();
                      } else {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(err)));
                      }
                    },
                    child: const Text('Message'),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class CircleSearchPanel extends StatefulWidget {
  final ChatService chat;
  final ValueChanged<String> onOpenChannelId;

  const CircleSearchPanel({
    super.key,
    required this.chat,
    required this.onOpenChannelId,
  });

  @override
  State<CircleSearchPanel> createState() => _CircleSearchPanelState();
}

class _CircleSearchPanelState extends State<CircleSearchPanel> {
  final _ctrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    if (!mounted) return;
    setState(() => _loading = true);
    await widget.chat.searchCircleMessages(query);
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hits = widget.chat.circleSearchHits;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Search Messages',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _ctrl,
          onSubmitted: _search,
          decoration: InputDecoration(
            hintText: 'Search accessible channel and DM history...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: IconButton(
              tooltip: 'Run search',
              icon: const Icon(Icons.arrow_forward_rounded),
              onPressed: () => _search(_ctrl.text),
            ),
            filled: true,
            fillColor: AppColors.card(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.cardBorder(context)),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (hits.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Text(
              _ctrl.text.trim().isEmpty
                  ? 'Enter keywords to search across conversations you belong to.'
                  : 'No messages matched "${_ctrl.text.trim()}".',
              style: TextStyle(color: AppColors.textMuted(context)),
            ),
          )
        else
          ...hits.map((hit) {
            return Padding(
              key: ValueKey('hit-${hit.id}'),
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: AppColors.card(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: AppColors.cardBorder(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap: () => widget.onOpenChannelId(hit.channelId),
                  title: Text(
                    '#${hit.channelName} · ${hit.senderName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    hit.content,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class CircleProfilePrivacyPanel extends StatefulWidget {
  final ChatService chat;

  const CircleProfilePrivacyPanel({super.key, required this.chat});

  @override
  State<CircleProfilePrivacyPanel> createState() =>
      _CircleProfilePrivacyPanelState();
}

class _CircleProfilePrivacyPanelState extends State<CircleProfilePrivacyPanel> {
  final _nameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _statusCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _syncFromModel();
  }

  @override
  void didUpdateWidget(covariant CircleProfilePrivacyPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_nameCtrl.text.isEmpty && widget.chat.circleMe != null) {
      _syncFromModel();
    }
  }

  void _syncFromModel() {
    final me = widget.chat.circleMe;
    if (me != null) {
      _nameCtrl.text = me.fullName;
      _bioCtrl.text = me.bio ?? '';
      _statusCtrl.text = me.presence.customText ?? '';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _statusCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.chat.circleMe;
    final activeStatus = widget.chat.effectivePresenceStatus;
    final prefs = me?.preferences ?? const CirclePreferencesModel();
    final currentKey = ChatService.currentDeviceKey();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Profile, Presence & Privacy',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.cardBorder(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Availability Status',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (!widget.chat.isConnected)
                    TextButton.icon(
                      onPressed: () => widget.chat.reconnectPresence(),
                      icon: const Icon(Icons.sync_rounded, size: 15),
                      label: const Text('Reconnect live'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const ['ONLINE', 'IDLE', 'DND', 'INVISIBLE', 'FOCUS']
                    .map((st) {
                      return st;
                    })
                    .map((st) {
                      final selected = activeStatus == st;
                      return ChoiceChip(
                        label: Text(circleStatusLabel(st)),
                        selected: selected,
                        onSelected: (_) async {
                          await widget.chat.updateCircleProfile(status: st);
                        },
                      );
                    })
                    .toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Display Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _statusCtrl,
                decoration: const InputDecoration(
                  labelText: 'Custom Status Note',
                  hintText: 'e.g. Preparing lab submission',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _bioCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Bio'),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _saving
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          final err = await widget.chat.updateCircleProfile(
                            fullName: _nameCtrl.text,
                            bio: _bioCtrl.text,
                            customText: _statusCtrl.text,
                          );
                          if (!context.mounted) return;
                          setState(() => _saving = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(err ?? 'Circle profile saved'),
                            ),
                          );
                        },
                  child: const Text('Save Profile'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Material(
          color: AppColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: AppColors.cardBorder(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Privacy & Opt-in AI Controls',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Read Receipts',
                    style: TextStyle(fontSize: 13.5),
                  ),
                  value: prefs.readReceiptsEnabled,
                  onChanged: (v) => widget.chat.updateCirclePreferences({
                    'readReceiptsEnabled': v,
                  }),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Typing Indicators',
                    style: TextStyle(fontSize: 13.5),
                  ),
                  value: prefs.typingIndicatorsEnabled,
                  onChanged: (v) => widget.chat.updateCirclePreferences({
                    'typingIndicatorsEnabled': v,
                  }),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Hide Notification Previews',
                    style: TextStyle(fontSize: 13.5),
                  ),
                  value: prefs.privateNotificationPreview,
                  onChanged: (v) => widget.chat.updateCirclePreferences({
                    'privateNotificationPreview': v,
                  }),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Opt-in AI Assist',
                    style: TextStyle(fontSize: 13.5),
                  ),
                  subtitle: const Text(
                    'Disabled by default until explicitly enabled',
                  ),
                  value: prefs.aiAssistEnabled,
                  onChanged: (v) => widget.chat.updateCirclePreferences({
                    'aiAssistEnabled': v,
                  }),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Material(
          color: AppColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: AppColors.cardBorder(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Registered Devices (${widget.chat.devices.length})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                if (widget.chat.devices.isEmpty)
                  Text(
                    'No active device records synced yet.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textMuted(context),
                    ),
                  )
                else
                  ...widget.chat.devices.map((dev) {
                    final isCurrent = dev.deviceKey == currentKey;
                    return ListTile(
                      key: ValueKey('dev-${dev.id}'),
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        dev.platform == 'ANDROID' || dev.platform == 'IOS'
                            ? Icons.smartphone_rounded
                            : Icons.laptop_mac_rounded,
                      ),
                      title: Text(
                        isCurrent
                            ? '${dev.deviceName} (This device)'
                            : dev.deviceName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        dev.platform,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: IconButton(
                        tooltip: 'Revoke device',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.error,
                        ),
                        onPressed: () => widget.chat.revokeDevice(dev.id),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Material(
          color: AppColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: AppColors.cardBorder(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Blocked Users (${widget.chat.blockedUsers.length})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                if (widget.chat.blockedUsers.isEmpty)
                  Text(
                    'No blocked accounts.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textMuted(context),
                    ),
                  )
                else
                  ...widget.chat.blockedUsers.map((blk) {
                    return ListTile(
                      key: ValueKey('blk-${blk.id}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(blk.fullName ?? blk.blockedId),
                      subtitle: blk.username != null && blk.username!.isNotEmpty
                          ? Text('@${blk.username!}')
                          : null,
                      trailing: TextButton(
                        onPressed: () => widget.chat.unblockUser(blk.blockedId),
                        child: const Text('Unblock'),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FlutterAvatarDpCard(chat: widget.chat),
        FlutterStatusUpdatesSection(chat: widget.chat),
      ],
    );
  }
}

class CircleSavedPanel extends StatefulWidget {
  final ChatService chat;
  final ValueChanged<String> onOpenChannelId;

  const CircleSavedPanel({
    super.key,
    required this.chat,
    required this.onOpenChannelId,
  });

  @override
  State<CircleSavedPanel> createState() => _CircleSavedPanelState();
}

class _CircleSavedPanelState extends State<CircleSavedPanel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.chat.fetchSavedMessages();
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.chat.savedItems;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Saved Bookmarks',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Important messages saved across your channels and direct chats.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Refresh bookmarks',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => widget.chat.fetchSavedMessages(),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (widget.chat.isLoadingSaved)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (items.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Text(
              'No saved bookmarks yet. Long-press any message in a conversation and tap Save bookmark.',
              style: TextStyle(color: AppColors.textMuted(context)),
            ),
          )
        else
          ...items.map((item) {
            return Padding(
              key: ValueKey('saved-${item.id}'),
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: AppColors.card(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: AppColors.cardBorder(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            item.message.sender.fullName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: AppColors.accentEmerald,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () =>
                                widget.onOpenChannelId(item.channelId),
                            child: const Text('Jump'),
                          ),
                          TextButton(
                            onPressed: () =>
                                widget.chat.toggleSave(item.message.id),
                            child: const Text(
                              'Remove',
                              style: TextStyle(color: AppColors.error),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.message.content.isNotEmpty
                            ? item.message.content
                            : (item.message.fileName ?? 'Attachment'),
                        style: const TextStyle(fontSize: 13.5),
                      ),
                      if (item.note != null && item.note!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Note: ${item.note}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontStyle: FontStyle.italic,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class CircleCallsHubPanel extends StatelessWidget {
  final ChatService chat;

  const CircleCallsHubPanel({super.key, required this.chat});

  @override
  Widget build(BuildContext context) {
    final rooms = [...chat.directChats, ...chat.channels];
    final remoteOnly = chat.availableRemoteCalls.where((remote) {
      return !chat.activeCalls.any(
        (local) =>
            local.sessionId == remote.id || local.channelId == remote.channelId,
      );
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Cross-Device Voice & Video Hub',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          '1-on-1 cinema stage, simultaneous multi-calls, low-bandwidth safety, and instant device handoff.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textMuted(context)),
        ),
        const SizedBox(height: 14),

        // Adaptive Network Quality Profile Selector
        Material(
          color: AppColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: AppColors.cardBorder(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Default Call Quality & Bandwidth Mode',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: CallNetworkProfile.values.map((profile) {
                    final selected = chat.defaultNetworkProfile == profile;
                    return ChoiceChip(
                      label: Text(profile.shortLabel),
                      selected: selected,
                      onSelected: (_) => chat.setDefaultNetworkProfile(profile),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        FlutterCallsHistoryAndLinksSection(chat: chat),

        if (chat.activeCalls.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Active & Held Calls on This Device (${chat.activeCalls.length})',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ...chat.activeCalls.map((entry) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: AppColors.card(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: AppColors.cardBorder(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${entry.isOnHold ? "ON HOLD" : "LIVE"} · ${entry.networkProfile.shortLabel}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilledButton.tonal(
                            onPressed: () =>
                                chat.switchFocusedCall(entry.sessionId),
                            child: const Text('Focus'),
                          ),
                          OutlinedButton(
                            onPressed: () =>
                                chat.toggleHoldCall(entry.sessionId),
                            child: Text(entry.isOnHold ? 'Resume' : 'Hold'),
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(
                              Icons.call_end_rounded,
                              color: AppColors.error,
                              size: 16,
                            ),
                            label: const Text(
                              'Leave',
                              style: TextStyle(color: AppColors.error),
                            ),
                            onPressed: () => chat.leaveCall(
                              entry.sessionId,
                              endForAll: false,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],

        if (remoteOnly.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Ongoing Calls Across Your Devices (${remoteOnly.length})',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ...remoteOnly.map((session) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: AppColors.card(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: AppColors.cardBorder(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.isDirect
                            ? 'Direct 1-on-1 Call'
                            : '# ${session.channelName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${session.activeParticipantCount} active · ${session.mode}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.add_call, size: 16),
                            label: const Text('Join Alongside'),
                            onPressed: () async {
                              final err = await chat.joinRemoteSession(session);
                              if (err != null && context.mounted) {
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(SnackBar(content: Text(err)));
                              }
                            },
                          ),
                          FilledButton.icon(
                            icon: const Icon(
                              Icons.swap_horiz_rounded,
                              size: 16,
                            ),
                            label: const Text('Transfer Here'),
                            onPressed: () async {
                              final err = await chat.transferCallHere(session);
                              if (err != null && context.mounted) {
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(SnackBar(content: Text(err)));
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],

        const SizedBox(height: 14),
        const Text(
          'Start a Voice or Video Call',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (rooms.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Text(
              'No channels or direct chats yet. Add a classmate to start a call.',
              style: TextStyle(color: AppColors.textMuted(context)),
            ),
          )
        else
          ...rooms.map((room) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: AppColors.card(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: AppColors.cardBorder(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primaryContainer,
                    child: Icon(
                      room.isDirect ? Icons.person_rounded : Icons.tag_rounded,
                      color: AppColors.primary,
                      size: 18,
                    ),
                  ),
                  title: Text(
                    room.isDirect ? room.displayTitle : '# ${room.name}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    room.isDirect
                        ? '1-on-1 Cinema Stage'
                        : 'Group Room · Simulcast',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Start audio call in ${room.name}',
                        icon: const Icon(
                          Icons.call_rounded,
                          color: AppColors.primary,
                        ),
                        onPressed: () async {
                          final err = await chat.startOrJoinCall(
                            channel: room,
                            isVideo: false,
                          );
                          if (err != null && context.mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text(err)));
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Start video call in ${room.name}',
                        icon: const Icon(
                          Icons.videocam_rounded,
                          color: AppColors.accentEmerald,
                        ),
                        onPressed: () async {
                          final err = await chat.startOrJoinCall(
                            channel: room,
                            isVideo: true,
                          );
                          if (err != null && context.mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text(err)));
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
