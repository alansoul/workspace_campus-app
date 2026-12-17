// ============================================================================
// northstar_circle_panels.dart
// Purpose: Standalone Northstar Circle workspace panels, presence indicators,
//   peer discovery, global search, profile/privacy controls, saved bookmarks,
//   shared files, Gmail/GitHub MCP event sync, quiet-hours alerts, and calls hub.
// Role in app: Presentation panel suite in the chat feature; connects to
//   `ChatService`, `calls_and_status_widgets.dart`, and `rich_media_sheets.dart`,
//   invoking parent callbacks (`onNavigateSection`, `onOpenChannelId`,
//   `onOpenedConversation`) to switch sections or open chat conversations.
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';
import 'calls_and_status_widgets.dart';
import 'rich_media_sheets.dart';

/// Maps a Circle presence status code (case-insensitive) to its indicator `Color`.
///
/// Defaults to `AppColors.textSecondary` for `OFFLINE`, `INVISIBLE`, or unknown states.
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

/// Converts a raw Circle presence status code into a human-readable label.
///
/// Falls back to `'Offline'` for unrecognized or offline statuses.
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

/// Tappable status pill displaying the user's colored presence dot and status text.
///
/// Prefers `customText` when non-empty and falls back to `circleStatusLabel`.
class CirclePresenceChip extends StatelessWidget {
  /// Raw presence status string (for example `'ONLINE'` or `'DND'`).
  final String status;

  /// Optional custom status message set by the user.
  final String? customText;

  /// Callback invoked when the user taps the chip to edit status/presence.
  final VoidCallback onTap;

  /// Creates a presence status pill widget.
  const CirclePresenceChip({
    super.key,
    required this.status,
    this.customText,
    required this.onTap,
  });

  /// Builds an accessible rounded pill with a status dot and truncated label.
  @override
  Widget build(BuildContext context) {
    final dotColor = circleStatusColor(status);
    // Show custom status note if provided; otherwise use the standard status label.
    final label = (customText != null && customText!.trim().isNotEmpty)
        ? customText!.trim()
        : circleStatusLabel(status);

    // Expose combined status label to screen readers as a single button control.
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

/// Directory panel for discovering campus peers and starting direct chats.
///
/// Supports searching by name or `@username`, sharing a location pin,
/// blocking users, and opening direct conversations.
class CircleDiscoverPanel extends StatefulWidget {
  /// Active `ChatService` backing user search, blocking, and DM creation.
  final ChatService chat;

  /// Callback triggered after successfully opening or creating a direct chat.
  final VoidCallback onOpenedConversation;

  /// Creates a peer discovery panel.
  const CircleDiscoverPanel({
    super.key,
    required this.chat,
    required this.onOpenedConversation,
  });

  /// Creates mutable state for directory queries and loading indicator.
  @override
  State<CircleDiscoverPanel> createState() => _CircleDiscoverPanelState();
}

/// State for `CircleDiscoverPanel` managing query input and search progress.
class _CircleDiscoverPanelState extends State<CircleDiscoverPanel> {
  // Controller for the peer search box.
  final _queryCtrl = TextEditingController();
  // True while awaiting a user directory API response.
  bool _loading = false;

  /// Triggers an initial directory load after the first frame renders.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runSearch(''));
  }

  /// Disposes the directory search controller.
  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  /// Queries `ChatService.searchUsers` while safely managing `_loading` state.
  Future<void> _runSearch(String query) async {
    if (!mounted) return;
    setState(() => _loading = true);
    await widget.chat.searchUsers(query);
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  /// Builds the directory header, search input, and loading/empty/peer card list.
  @override
  Widget build(BuildContext context) {
    final users = widget.chat.directoryUsers;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Panel heading and subtitle.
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
        // Directory search box (submits on keyboard done or arrow button tap).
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
        // Render loading spinner, empty state, or matching campus peer cards.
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
                  // Initials avatar with overlaid live presence status dot.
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
                  // Peer name and `@username` handle.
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
                  // Quick actions: share location pin, block peer, or open DM.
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
                        // Surface server errors via snackbar when DM creation fails.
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

/// Global Circle search panel covering accessible messages and active members.
///
/// Debounces live typing (`260ms`) and queries message search and the user
/// directory concurrently.
class CircleSearchPanel extends StatefulWidget {
  /// Active `ChatService` handling message and peer search requests.
  final ChatService chat;

  /// Callback invoked when the user taps a message hit to jump to its channel.
  final ValueChanged<String> onOpenChannelId;

  /// Optional callback invoked after starting a direct chat from a user hit.
  final VoidCallback? onOpenedConversation;

  /// Creates the global Circle search panel.
  const CircleSearchPanel({
    super.key,
    required this.chat,
    required this.onOpenChannelId,
    this.onOpenedConversation,
  });

  /// Creates mutable state for debounced search input and loading flags.
  @override
  State<CircleSearchPanel> createState() => _CircleSearchPanelState();
}

/// State for `CircleSearchPanel` managing query debounce and result rendering.
class _CircleSearchPanelState extends State<CircleSearchPanel> {
  // Search input controller and optional 260ms typing debounce timer.
  final _ctrl = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  // Tracks last executed query so blank searches suppress stale peer hits.
  String _lastQuery = '';

  /// Cancels any active debounce timer and disposes the search controller.
  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  /// Runs message and user searches in parallel for the trimmed `query`.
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

  /// Debounces text changes by 260ms so typing does not spam search endpoints.
  void _onChangedDebounced(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 260), () {
      if (mounted) unawaited(_search(val));
    });
  }

  /// Builds the reactive search bar, error banner, message hits, and people hits.
  @override
  Widget build(BuildContext context) {
    // Rebuild whenever `ChatService` updates search results or error state.
    return ListenableBuilder(
      listenable: widget.chat,
      builder: (context, _) {
        final hits = widget.chat.circleSearchHits;
        // Hide directory results until the user enters a non-empty query.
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
            // Search box with inline clear and manual submit buttons.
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
            // Show spinner while querying, or render error/empty/results sections.
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              // Error banner fallback if backend search returned a failure message.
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
              // Matching message hits section; tapping opens the source conversation.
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
              // Matching people section with one-tap DM launcher.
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

/// Settings panel for Circle profile details, availability presence, privacy
/// toggles, registered devices, blocked accounts, and DP/status updates.
class CircleProfilePrivacyPanel extends StatefulWidget {
  /// Active `ChatService` backing profile, preferences, devices, and blocks.
  final ChatService chat;

  /// Creates the profile, presence, and privacy management panel.
  const CircleProfilePrivacyPanel({super.key, required this.chat});

  /// Creates mutable state for editable profile fields and save progress.
  @override
  State<CircleProfilePrivacyPanel> createState() =>
      _CircleProfilePrivacyPanelState();
}

/// State for `CircleProfilePrivacyPanel` syncing text inputs with `circleMe`.
class _CircleProfilePrivacyPanelState extends State<CircleProfilePrivacyPanel> {
  // Controllers for editable profile fields synced from `ChatService.circleMe`.
  final _nameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _statusCtrl = TextEditingController();
  bool _saving = false;

  /// Populates profile input fields from the cached user model on mount.
  @override
  void initState() {
    super.initState();
    _syncFromModel();
  }

  /// Hydrates profile fields if `circleMe` finishes loading after initial mount.
  @override
  void didUpdateWidget(covariant CircleProfilePrivacyPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_nameCtrl.text.isEmpty && widget.chat.circleMe != null) {
      _syncFromModel();
    }
  }

  /// Copies `circleMe` profile fields into the text controllers when available.
  void _syncFromModel() {
    final me = widget.chat.circleMe;
    if (me != null) {
      _nameCtrl.text = me.fullName;
      _bioCtrl.text = me.bio ?? '';
      _statusCtrl.text = me.presence.customText ?? '';
    }
  }

  /// Disposes all profile text editing controllers.
  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _statusCtrl.dispose();
    super.dispose();
  }

  /// Builds the presence/profile editor, privacy switches, device list, blocklist,
  /// avatar card, and 24-hour status updates section.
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
        // Availability chips, live socket reconnect trigger, and profile text editor.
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
                  // Offer one-tap reconnect when realtime presence socket is offline.
                  if (!widget.chat.isConnected)
                    TextButton.icon(
                      onPressed: () => widget.chat.reconnectPresence(),
                      icon: const Icon(Icons.sync_rounded, size: 15),
                      label: const Text('Reconnect live'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              // Presence preset selector chips (`ONLINE`, `IDLE`, `DND`, `INVISIBLE`, `FOCUS`).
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
        // Privacy and opt-in AI switches persisted to Circle preferences.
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
        // Registered devices section with platform icon and revocation button.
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
                    // Highlight the device matching the local installation key.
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
        // Blocked users list with instant unblock action.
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
        // Profile display picture uploader and 24-hour status updates widgets.
        FlutterAvatarDpCard(chat: widget.chat),
        FlutterStatusUpdatesSection(chat: widget.chat),
      ],
    );
  }
}

/// Panel listing messages bookmarked across channels and direct conversations.
class CircleSavedPanel extends StatefulWidget {
  /// Active `ChatService` providing bookmark retrieval and toggle actions.
  final ChatService chat;

  /// Callback invoked when tapping `Jump` to open the bookmark's source chat.
  final ValueChanged<String> onOpenChannelId;

  /// Creates the saved bookmarks panel.
  const CircleSavedPanel({
    super.key,
    required this.chat,
    required this.onOpenChannelId,
  });

  /// Creates state that loads saved messages on mount.
  @override
  State<CircleSavedPanel> createState() => _CircleSavedPanelState();
}

/// State for `CircleSavedPanel` that fetches bookmarks after the initial frame.
class _CircleSavedPanelState extends State<CircleSavedPanel> {
  /// Requests the latest saved bookmarks once the first widget frame settles.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.chat.fetchSavedMessages();
    });
  }

  /// Builds the header bar and loading, empty, or bookmarked message cards.
  @override
  Widget build(BuildContext context) {
    final items = widget.chat.savedItems;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header with manual refresh action.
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
        // Loading state, empty bookmark hint, or saved message cards.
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
                      // Sender name paired with channel jump and bookmark removal buttons.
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
                      // Show message body, falling back to attachment name if text is empty.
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

/// Overview home panel for Northstar Circle with summary stats, quick section
/// shortcuts, and previews of active channels and direct messages.
class CircleHomePanel extends StatelessWidget {
  /// Active `ChatService` supplying channels, DMs, and live connection metrics.
  final ChatService chat;

  /// Callback invoked when tapping a shortcut pill (`messages`, `updates`, `events`, `files`).
  final void Function(String targetSection) onNavigateSection;

  /// Callback invoked when tapping a channel or DM preview tile.
  final ValueChanged<String> onOpenChannelId;

  /// Creates the Northstar Circle overview home panel.
  const CircleHomePanel({
    super.key,
    required this.chat,
    required this.onNavigateSection,
    required this.onOpenChannelId,
  });

  /// Builds the welcome gradient hero, shortcut pills, and channel/DM previews.
  @override
  Widget build(BuildContext context) {
    final me = chat.circleMe;
    // Sum unread message counts across both group channels and direct chats.
    final unreadTotal = [...chat.channels, ...chat.directChats]
        .fold<int>(0, (sum, c) => sum + c.unreadCount);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Welcome banner with live status summary and quick section navigation buttons.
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
        // Top 6 campus channels preview with unread count pills.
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
        // Top 6 recent direct messages preview.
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

/// Panel hosting 24-hour expiring text and photo status updates.
class CircleUpdatesPanel extends StatelessWidget {
  /// Active `ChatService` powering status updates feed and publishing.
  final ChatService chat;

  /// Creates the 24-hour status updates panel.
  const CircleUpdatesPanel({super.key, required this.chat});

  /// Builds the section heading and delegates update list/composer to `FlutterStatusUpdatesSection`.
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

/// Panel browsing files and media shared across all chats or the active channel.
///
/// Supports scope (`All Chats` vs. `This Chat`) and media type filters,
/// resolving authenticated download URLs before opening files externally.
class CircleFilesPanel extends StatefulWidget {
  /// Active `ChatService` providing file queries and tokenized media URLs.
  final ChatService chat;

  /// Creates the shared files and media panel.
  const CircleFilesPanel({super.key, required this.chat});

  /// Creates state tracking scope and media-type filter chips.
  @override
  State<CircleFilesPanel> createState() => _CircleFilesPanelState();
}

/// State for `CircleFilesPanel` managing active scope and file-type filters.
class _CircleFilesPanelState extends State<CircleFilesPanel> {
  // Scope (`'all'` or `'channel'`) and active file category filter.
  String _scope = 'all';
  String _typeFilter = 'ALL';

  /// Fetches the initial unfiltered list of shared files after first frame.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  /// Queries `ChatService.fetchCircleFiles` with the current scope and type filter.
  void _reload() {
    if (!mounted) return;
    unawaited(
      widget.chat.fetchCircleFiles(
        // Only pass `channelId` when filtering to the currently selected channel.
        channelId: _scope == 'channel' ? widget.chat.currentChannel?.id : null,
        fileType: _typeFilter,
      ),
    );
  }

  /// Builds the filter bar and reactive list of shared media/document cards.
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.chat,
      builder: (context, _) {
        final files = widget.chat.circleFiles;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Header row with manual refresh trigger.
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
            // Conversation scope filter chips (`This Chat` is shown when a channel is open).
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
            // Horizontal media-type filter strip.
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
            // Loading spinner, empty state, or openable shared file cards.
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
                // Attach auth token if needed before launching the file externally.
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

/// Panel unifying Gmail event sync, GitHub MCP token/repo integration, Circle
/// chat events, and campus-wide event listings.
class CircleEventsAndMcpPanel extends StatefulWidget {
  /// Active `ChatService` handling Gmail OAuth, GitHub MCP, and event feeds.
  final ChatService chat;

  /// Callback invoked when opening a Circle chat event's source channel.
  final ValueChanged<String> onOpenChannelId;

  /// Creates the events and MCP connectors panel.
  const CircleEventsAndMcpPanel({
    super.key,
    required this.chat,
    required this.onOpenChannelId,
  });

  /// Creates state tracking Gmail sync progress and GitHub token dialog flow.
  @override
  State<CircleEventsAndMcpPanel> createState() => _CircleEventsAndMcpPanelState();
}

/// State for `CircleEventsAndMcpPanel` coordinating OAuth/sync and MCP dialogs.
class _CircleEventsAndMcpPanelState extends State<CircleEventsAndMcpPanel> {
  // Prevents duplicate Gmail OAuth/sync requests while an operation is active.
  bool _syncing = false;

  /// Fetches the unified Gmail, chat, and campus events feed after first frame.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.chat.fetchCircleEventsUnified());
    });
  }

  /// Launches Gmail OAuth in the browser when disconnected or re-syncs events.
  ///
  /// Falls back to re-opening Gmail OAuth if the sync endpoint returns
  /// `'AUTH_REQUIRED'`, and always clears `_syncing` in `finally`.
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
      // Backend returns `'AUTH_REQUIRED'` when existing Gmail credentials expired.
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

  /// Opens a modal dialog to submit and verify a GitHub Personal Access Token.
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
                        // Keep dialog open and show validation/API error inline.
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

  /// Builds the Gmail/GitHub connector cards and synced event lists.
  @override
  Widget build(BuildContext context) {
    // Listen to `ChatService` so connector status and synced feeds update live.
    return ListenableBuilder(
      listenable: widget.chat,
      builder: (context, _) {
        final chat = widget.chat;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Header row with manual unified events refresh.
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

            // GitHub MCP Card (token connection, repo counter, and top 5 repositories)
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

            // Synced Gmail calendar/event entries with external email link.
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

            // Event cards posted inside Circle channels with jump-to-chat button.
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

            // University-wide campus event announcements.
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

/// Panel for configuring notification privacy previews, quiet hours, and
/// viewing realtime socket health.
class CircleAlertsPanel extends StatefulWidget {
  /// Active `ChatService` holding notification preferences and socket state.
  final ChatService chat;

  /// Creates the notifications and quiet-hours panel.
  const CircleAlertsPanel({super.key, required this.chat});

  /// Creates state holding the quiet-hours `HH:MM` text controllers.
  @override
  State<CircleAlertsPanel> createState() => _CircleAlertsPanelState();
}

/// State for `CircleAlertsPanel` managing quiet-hours start and end fields.
class _CircleAlertsPanelState extends State<CircleAlertsPanel> {
  // `HH:MM` input controllers for quiet-hours schedule boundaries.
  final _quietStartCtrl = TextEditingController();
  final _quietEndCtrl = TextEditingController();

  /// Disposes quiet-hours text editing controllers.
  @override
  void dispose() {
    _quietStartCtrl.dispose();
    _quietEndCtrl.dispose();
    super.dispose();
  }

  /// Builds notification preview switch, quiet-hours editor, and socket status row.
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.chat,
      builder: (context, _) {
        final prefs = widget.chat.circleMe?.preferences;
        // Hydrate controllers once when empty so live rebuilds do not overwrite unsaved input.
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
            // Card grouping notification preview toggle, quiet hours form, and socket indicator.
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
                            // Send `null` when cleared so the backend disables quiet hours.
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
                  // Live WebSocket connection health status indicator.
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

/// Cross-device voice and video calls hub panel.
///
/// Lets users configure default network bandwidth profiles, manage active/held
/// calls, join or transfer calls running on other signed-in devices, and start
/// new audio or video calls in any direct chat or channel.
class CircleCallsHubPanel extends StatelessWidget {
  /// Active `ChatService` managing call sessions, profiles, and handoffs.
  final ChatService chat;

  /// Creates the cross-device voice and video calls hub panel.
  const CircleCallsHubPanel({super.key, required this.chat});

  /// Builds network profile chips, active/remote call cards, and callable room directory.
  @override
  Widget build(BuildContext context) {
    // Combine DMs and group channels as callable destinations.
    final rooms = [...chat.directChats, ...chat.channels];
    // Filter out sessions already joined on this device so only remote sessions appear below.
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
        // Recent call history and shareable call-link controls.
        FlutterCallsHistoryAndLinksSection(chat: chat),

        // Calls currently active or held on this device (supports focus, hold, and leave).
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

        // Ongoing calls on other signed-in devices that can be joined or transferred here.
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
        // Directory of DMs and group channels for launching new audio or video calls.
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
