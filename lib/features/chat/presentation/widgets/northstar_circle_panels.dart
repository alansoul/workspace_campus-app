import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/external_url_helper.dart';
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
  final VoidCallback? onOpenedConversation;

  const CircleSearchPanel({
    super.key,
    required this.chat,
    required this.onOpenChannelId,
    this.onOpenedConversation,
  });

  @override
  State<CircleSearchPanel> createState() => _CircleSearchPanelState();
}

class _CircleSearchPanelState extends State<CircleSearchPanel> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  String _lastQuery = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    _debounce?.cancel();
    final trimmed = query.trim();
    if (!mounted) return;
    setState(() {
      _loading = true;
      _lastQuery = trimmed;
    });
    await Future.wait([
      widget.chat.searchCircleMessages(trimmed),
      widget.chat.searchUsers(trimmed),
    ]);
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  void _onChangedDebounced(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 260), () {
      if (mounted) unawaited(_search(val));
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.chat,
      builder: (context, _) {
        final hits = widget.chat.circleSearchHits;
        final users = _lastQuery.isEmpty ? const <CircleSearchUserModel>[] : widget.chat.directoryUsers;
        final err = widget.chat.circleSearchError;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Global Circle Search',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Search accessible messages and active campus members.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textMuted(context)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              onChanged: _onChangedDebounced,
              onSubmitted: _search,
              decoration: InputDecoration(
                hintText: 'Search messages or people...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_ctrl.text.isNotEmpty)
                      IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _ctrl.clear();
                          unawaited(_search(''));
                        },
                      ),
                    IconButton(
                      tooltip: 'Run search',
                      icon: const Icon(Icons.arrow_forward_rounded),
                      onPressed: () => _search(_ctrl.text),
                    ),
                  ],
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
            else ...[
              if (err != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(err, style: const TextStyle(color: AppColors.error)),
                  ),
                ),
              if (_lastQuery.isEmpty && hits.isEmpty && users.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.card(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder(context)),
                  ),
                  child: Text(
                    'Enter keywords to search across messages, files, and people.',
                    style: TextStyle(color: AppColors.textMuted(context)),
                  ),
                )
              else ...[
              Text(
                'MESSAGES (${hits.length})',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted(context),
                ),
              ),
              const SizedBox(height: 8),
              if (hits.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    'No matching messages in your channels.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textMuted(context)),
                  ),
                )
              else
                ...hits.map((hit) {
                  final chLabel = hit.isDirect
                      ? 'Direct Message'
                      : '#${hit.channelName}';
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
                          '$chLabel · ${hit.senderName}',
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
              const SizedBox(height: 12),
              Text(
                'PEOPLE (${users.length})',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted(context),
                ),
              ),
              const SizedBox(height: 8),
              if (users.isEmpty)
                Text(
                  'No matching active peers.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textMuted(context)),
                )
              else
                ...users.map((peer) {
                  return Padding(
                    key: ValueKey('search-user-${peer.id}'),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: AppColors.card(context),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: AppColors.cardBorder(context)),
                      ),
                      child: ListTile(
                        title: Text(
                          peer.fullName,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                        subtitle: Text(
                          peer.username.isNotEmpty ? '@${peer.username}' : 'Campus peer',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: FilledButton.tonal(
                          onPressed: () async {
                            final dmErr = await widget.chat.startDirectChat(
                              '',
                              targetUserId: peer.id,
                            );
                            if (dmErr == null) {
                              widget.onOpenedConversation?.call();
                            }
                          },
                          child: const Text('Message'),
                        ),
                      ),
                    ),
                  );
                }),
            ],
            ],
          ],
        );
      },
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

class CircleHomePanel extends StatelessWidget {
  final ChatService chat;
  final void Function(String targetSection) onNavigateSection;
  final ValueChanged<String> onOpenChannelId;

  const CircleHomePanel({
    super.key,
    required this.chat,
    required this.onNavigateSection,
    required this.onOpenChannelId,
  });

  @override
  Widget build(BuildContext context) {
    final me = chat.circleMe;
    final unreadTotal = [...chat.channels, ...chat.directChats]
        .fold<int>(0, (sum, c) => sum + c.unreadCount);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF008069), Color(0xFF065F46)],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome, ${me?.fullName ?? 'Campus Peer'}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${chat.isConnected ? 'Connected live' : 'Syncing'} · $unreadTotal unread · ${chat.onlineMembers.length} online peers',
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => onNavigateSection('messages'),
                    icon: const Icon(Icons.chat_bubble_rounded, size: 16),
                    label: const Text('Messages'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => onNavigateSection('updates'),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text('24h Updates'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => onNavigateSection('events'),
                    icon: const Icon(Icons.event_rounded, size: 16),
                    label: const Text('Events & Gmail'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => onNavigateSection('files'),
                    icon: const Icon(Icons.folder_open_rounded, size: 16),
                    label: const Text('Files'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Campus Channels',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        ...chat.channels.take(6).map(
              (ch) => Card(
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.tag_rounded, color: AppColors.accentEmerald),
                  title: Text('#${ch.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  trailing: ch.unreadCount > 0
                      ? CircleAvatar(
                          radius: 10,
                          backgroundColor: AppColors.accentEmerald,
                          child: Text(
                            '${ch.unreadCount}',
                            style: const TextStyle(color: Colors.white, fontSize: 10),
                          ),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () => onOpenChannelId(ch.id),
                ),
              ),
            ),
        const SizedBox(height: 14),
        const Text(
          'Recent Direct Messages',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        ...chat.directChats.take(6).map(
              (dm) => Card(
                child: ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primaryContainer,
                    child: Text(
                      dm.displayTitle.isNotEmpty ? dm.displayTitle[0].toUpperCase() : 'P',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  title: Text(dm.displayTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => onOpenChannelId(dm.id),
                ),
              ),
            ),
      ],
    );
  }
}

class CircleUpdatesPanel extends StatelessWidget {
  final ChatService chat;

  const CircleUpdatesPanel({super.key, required this.chat});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Status & 24h Updates',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Share WhatsApp-style text or photo updates that expire after 24 hours. Edit or remove anytime.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textMuted(context)),
        ),
        const SizedBox(height: 14),
        FlutterStatusUpdatesSection(chat: chat),
      ],
    );
  }
}

class CircleFilesPanel extends StatefulWidget {
  final ChatService chat;

  const CircleFilesPanel({super.key, required this.chat});

  @override
  State<CircleFilesPanel> createState() => _CircleFilesPanelState();
}

class _CircleFilesPanelState extends State<CircleFilesPanel> {
  String _scope = 'all';
  String _typeFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    if (!mounted) return;
    unawaited(
      widget.chat.fetchCircleFiles(
        channelId: _scope == 'channel' ? widget.chat.currentChannel?.id : null,
        fileType: _typeFilter,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.chat,
      builder: (context, _) {
        final files = widget.chat.circleFiles;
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
                        'Shared Files & Media',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Persistent documents, images, audio & videos synced across all devices.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh files',
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: _reload,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('All Chats'),
                  selected: _scope == 'all',
                  onSelected: (_) {
                    setState(() => _scope = 'all');
                    _reload();
                  },
                ),
                if (widget.chat.currentChannel != null)
                  ChoiceChip(
                    label: const Text('This Chat'),
                    selected: _scope == 'channel',
                    onSelected: (_) {
                      setState(() => _scope = 'channel');
                      _reload();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['ALL', 'IMAGE', 'PDF', 'DOCUMENT', 'VIDEO', 'AUDIO'].map((t) {
                  final selected = _typeFilter == t;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(t == 'ALL' ? 'All Files' : t),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _typeFilter = t);
                        _reload();
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            if (widget.chat.isLoadingFiles)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (files.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.card(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder(context)),
                ),
                child: Text(
                  'No shared files matched this filter.',
                  style: TextStyle(color: AppColors.textMuted(context)),
                ),
              )
            else
              ...files.map((f) {
                final resolved = widget.chat.resolveMediaUrlWithToken(f.fileUrl) ?? f.fileUrl;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.insert_drive_file_rounded, color: AppColors.accentEmerald),
                    title: Text(
                      f.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    subtitle: Text(
                      '${f.fileType} · ${f.channelName} · Shared by ${f.senderName}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () => openExternalUrlSafely(context, resolved, label: f.fileName),
                      child: const Text('Open'),
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

class CircleEventsAndMcpPanel extends StatefulWidget {
  final ChatService chat;
  final ValueChanged<String> onOpenChannelId;

  const CircleEventsAndMcpPanel({
    super.key,
    required this.chat,
    required this.onOpenChannelId,
  });

  @override
  State<CircleEventsAndMcpPanel> createState() => _CircleEventsAndMcpPanelState();
}

class _CircleEventsAndMcpPanelState extends State<CircleEventsAndMcpPanel> {
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.chat.fetchCircleEventsUnified());
    });
  }

  Future<void> _connectOrSyncGmail() async {
    setState(() => _syncing = true);
    try {
      if (!widget.chat.gmailConnected) {
        final url = await widget.chat.getGmailConnectUrl(returnTo: 'mobile');
        if (url != null && mounted) {
          await openExternalUrlSafely(context, url, label: 'Gmail OAuth');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Complete Gmail login in browser, then tap Refresh/Sync Events.'),
              ),
            );
          }
          return;
        }
      }
      final msg = await widget.chat.runGmailEventSync();
      if (msg == 'AUTH_REQUIRED') {
        final url = await widget.chat.getGmailConnectUrl(returnTo: 'mobile');
        if (url != null && mounted) {
          await openExternalUrlSafely(context, url, label: 'Gmail OAuth');
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _openGithubTokenDialog() async {
    final ctrl = TextEditingController();
    String? errMsg;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Connect GitHub MCP', style: TextStyle(fontWeight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Paste a GitHub Personal Access Token (read:user, repo) to sync your live repositories and profile across Web, Mobile & Desktop.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'GitHub Token',
                  hintText: 'ghp_... or github_pat_...',
                ),
              ),
              if (errMsg != null) ...[
                const SizedBox(height: 8),
                Text(errMsg!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
              ],
            ],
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
                      if (ctrl.text.trim().isEmpty) return;
                      setDialogState(() {
                        saving = true;
                        errMsg = null;
                      });
                      final err = await widget.chat.connectGithubToken(ctrl.text);
                      if (!ctx.mounted) return;
                      if (err != null) {
                        setDialogState(() {
                          saving = false;
                          errMsg = err;
                        });
                      } else {
                        Navigator.of(ctx).pop();
                      }
                    },
              child: Text(saving ? 'Verifying...' : 'Connect'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.chat,
      builder: (context, _) {
        final chat = widget.chat;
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
                        'Events, Gmail Sync & GitHub MCP',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Real Gmail event ingestion, Google Calendar links, and live GitHub MCP tools.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: () => chat.fetchCircleEventsUnified(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Gmail MCP Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.mail_outline_rounded, color: AppColors.accentEmerald),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            chat.gmailConnected
                                ? 'Gmail Connected (${chat.gmailEmail ?? "Active"})'
                                : 'Gmail Event Sync Not Connected',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        FilledButton.icon(
                          onPressed: _syncing ? null : _connectOrSyncGmail,
                          icon: Icon(
                            chat.gmailConnected ? Icons.sync_rounded : Icons.login_rounded,
                            size: 16,
                          ),
                          label: Text(
                            _syncing
                                ? 'Working...'
                                : (chat.gmailConnected ? 'Sync Gmail Events' : 'Connect Real Gmail'),
                          ),
                        ),
                        if (chat.gmailConnected)
                          TextButton(
                            onPressed: chat.disconnectGmail,
                            child: const Text('Disconnect', style: TextStyle(color: AppColors.error)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // GitHub MCP Card
            Card(
              margin: const EdgeInsets.only(top: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.code_rounded, color: Color(0xFF4F46E5)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            chat.githubConnected
                                ? 'GitHub MCP Connected (${chat.githubHandle ?? "Active"})'
                                : 'GitHub MCP Connector',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: _openGithubTokenDialog,
                          icon: const Icon(Icons.vpn_key_outlined, size: 16),
                          label: Text(chat.githubConnected ? 'Update Token' : 'Connect GitHub MCP'),
                        ),
                        if (chat.githubConnected) ...[
                          OutlinedButton(
                            onPressed: chat.fetchGithubRepos,
                            child: Text('Repos (${chat.githubRepos.length})'),
                          ),
                          TextButton(
                            onPressed: chat.disconnectGithub,
                            child: const Text('Disconnect', style: TextStyle(color: AppColors.error)),
                          ),
                        ],
                      ],
                    ),
                    if (chat.githubRepos.isNotEmpty) ...[
                      const Divider(height: 18),
                      ...chat.githubRepos.take(5).map(
                        (r) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(r.fullName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          subtitle: Text(
                            '${r.language ?? "Code"} · ★ ${r.stars}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.open_in_new_rounded, size: 16),
                            onPressed: () => openExternalUrlSafely(context, r.url, label: r.fullName),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            if (chat.gmailEvents.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'SYNCED GMAIL EVENTS (${chat.gmailEvents.length})',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.accentEmerald),
              ),
              const SizedBox(height: 8),
              ...chat.gmailEvents.map(
                (ev) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(ev.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    subtitle: Text(
                      '${ev.organizer ?? "Gmail"} · ${ev.venue ?? ev.startsAt.toLocal().toString().split(" ").first}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: ev.sourceUrl != null
                        ? IconButton(
                            tooltip: 'Open in Gmail',
                            icon: const Icon(Icons.open_in_new_rounded, size: 18),
                            onPressed: () => openExternalUrlSafely(context, ev.sourceUrl!, label: ev.title),
                          )
                        : null,
                  ),
                ),
              ),
            ],

            if (chat.unifiedChatEvents.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'CIRCLE CHAT EVENTS (${chat.unifiedChatEvents.length})',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...chat.unifiedChatEvents.map((ce) {
                final title = ce['title']?.toString() ?? 'Event';
                final channelId = ce['channelId']?.toString() ?? '';
                final channelName = ce['channelName']?.toString() ?? '';
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(channelName),
                    trailing: TextButton(
                      onPressed: channelId.isEmpty ? null : () => widget.onOpenChannelId(channelId),
                      child: const Text('Open Chat'),
                    ),
                  ),
                );
              }),
            ],

            if (chat.unifiedCampusEvents.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'CAMPUS EVENTS (${chat.unifiedCampusEvents.length})',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...chat.unifiedCampusEvents.map(
                (ev) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(ev['title']?.toString() ?? 'Campus Event', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(ev['description']?.toString() ?? ''),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class CircleAlertsPanel extends StatefulWidget {
  final ChatService chat;

  const CircleAlertsPanel({super.key, required this.chat});

  @override
  State<CircleAlertsPanel> createState() => _CircleAlertsPanelState();
}

class _CircleAlertsPanelState extends State<CircleAlertsPanel> {
  final _quietStartCtrl = TextEditingController();
  final _quietEndCtrl = TextEditingController();

  @override
  void dispose() {
    _quietStartCtrl.dispose();
    _quietEndCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.chat,
      builder: (context, _) {
        final prefs = widget.chat.circleMe?.preferences;
        if (_quietStartCtrl.text.isEmpty && (prefs?.quietHoursStart ?? '').isNotEmpty) {
          _quietStartCtrl.text = prefs!.quietHoursStart!;
        }
        if (_quietEndCtrl.text.isEmpty && (prefs?.quietHoursEnd ?? '').isNotEmpty) {
          _quietEndCtrl.text = prefs!.quietHoursEnd!;
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Notifications & Quiet Hours',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Control lock-screen privacy previews, quiet focus schedules, and live socket status.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textMuted(context)),
            ),
            const SizedBox(height: 14),
            Card(
              child: Column(
                children: [
                  SwitchListTile.adaptive(
                    title: const Text(
                      'Hide message preview in notifications',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    subtitle: const Text(
                      'Omit message body text in push & toast banners.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: prefs?.privateNotificationPreview ?? false,
                    onChanged: (v) => widget.chat.updateCirclePreferences({
                      'privateNotificationPreview': v,
                    }),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Quiet Hours Schedule (HH:MM)',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _quietStartCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Start (e.g. 22:00)',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _quietEndCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'End (e.g. 07:00)',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        FilledButton(
                          onPressed: () {
                            final start = _quietStartCtrl.text.trim();
                            final end = _quietEndCtrl.text.trim();
                            widget.chat.updateCirclePreferences({
                              'quietHoursStart': start.isEmpty ? null : start,
                              'quietHoursEnd': end.isEmpty ? null : end,
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Quiet hours preference saved.')),
                            );
                          },
                          child: const Text('Save Quiet Hours'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(
                      Icons.circle,
                      size: 12,
                      color: widget.chat.isConnected ? AppColors.success : AppColors.warning,
                    ),
                    title: Text(
                      'Realtime Socket: ${widget.chat.isConnected ? "Connected & Receiving" : "Reconnecting..."}',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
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
