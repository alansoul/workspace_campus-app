// ============================================================================
// campus_chat_screen.dart
// Purpose: Primary responsive chat workspace for Northstar Circle, supporting
//          channels, direct messages, Spaces, message threads, rich attachments,
//          voice notes, reactions, and live audio/video calls.
// Role in app: Consumes `chatServiceProvider` (`ChatService`) and
//              `authControllerProvider` to switch between a multi-pane desktop
//              layout (`width >= 900`) and a tabbed mobile layout (`width < 900`).
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';
import '../widgets/adaptive_video_call_sheet.dart';
import '../widgets/commerce_event_widgets.dart';
import '../widgets/northstar_circle_panels.dart';
import '../widgets/northstar_communities_workbench.dart';
import '../widgets/rich_media_sheets.dart';
import '../widgets/voice_note_widgets.dart';
import '../widgets/whatsapp_emoji_picker.dart';

/// Responsive Campus Chat / Northstar Circle screen.
///
/// Accepts an optional `initialChannelId` when opened from a dashboard card or
/// notification deep link so the matching channel or DM opens automatically.
class CampusChatScreen extends ConsumerStatefulWidget {
  /// Creates the Campus Chat screen, optionally targeting `initialChannelId`.
  const CampusChatScreen({super.key, this.initialChannelId});

  /// Optional channel or DM identifier to auto-select once rooms finish loading.
  final String? initialChannelId;

  /// Creates the mutable state object that manages layout navigation and composer state.
  @override
  ConsumerState<CampusChatScreen> createState() => _CampusChatScreenState();
}

/// Manages chat navigation state, message filtering, draft sync, and call overlays.
class _CampusChatScreenState extends ConsumerState<CampusChatScreen> {
  // Quick-pick emojis rendered along the top of the message action sheet.
  static const _quickReactions = ['👍', '❤️', '😂', '🔥', '🎉', '👏'];

  // Text input controllers for the message composer, thread search, and desktop sidebar filter.
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _desktopSidebarSearchCtrl =
      TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // Debounce timer for typing indicators and guards to avoid duplicate draft/read updates.
  Timer? _typingStopTimer;
  String? _lastChannelId;
  String? _lastMarkedReadId;

  // Navigation indices across mobile section chips, mobile bottom bar, and desktop rail.
  int _sectionIndex =
      0; // 0: Thread, 1: Channels, 2: Directs, 3: Online, 4: Saved, 5: Spaces, 6: Events, 7: Files, 8: Alerts, 9: Discover, 10: Home, 11: Circle Me, 12: Updates
  int _mobileNavIndex =
      0; // 0: Inbox, 1: Calls, 2: Discover, 3: Search, 4: Profile
  int _desktopNavIndex =
      1; // 0: Home, 1: Messages, 2: Updates, 3: Spaces, 4: Calls, 5: Saved, 6: Events, 7: Discover, 8: Files, 9: Alerts, 10: Search, 11: Circle Me
  // Tracks whether desktop Spaces view shows an active Space channel instead of the Space Hub.
  bool _desktopSpaceChatOpen = false;

  // UI visibility toggles and transient async state flags.
  bool _showSearch = false;
  bool _showPinnedOnly = false;
  bool _showEmojiStrip = false;
  bool _showVoiceRecorder = false;
  bool _isUploadingAttachment = false;
  bool _appliedInitialChannel = false;

  // Active sidebar filters and composer reply/edit target state.
  String _inboxFilter = 'all';
  String _desktopSidebarQuery = '';
  String _editReplyPrefix = '';
  ChatMessageModel? _replyingTo;
  ChatMessageModel? _editingMessage;

  /// Returns `true` if `ch` matches the active desktop sidebar `_inboxFilter`.
  bool _matchesInboxFilter(ChatChannelModel ch) {
    final archived = ch.userState.isArchived;
    // Archived conversations only appear when the user explicitly selects the Archived chip.
    if (_inboxFilter == 'archived') return archived;
    if (archived) return false;
    if (_inboxFilter == 'unread') return ch.unreadCount > 0;
    if (_inboxFilter == 'favorites') return ch.userState.isFavorite;
    return true;
  }

  /// Opens a bottom sheet to pin, favorite, mute, or archive `ch`.
  void _openConversationStateSheet(ChatService chat, ChatChannelModel ch) {
    final st = ch.userState;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.push_pin_outlined),
              title: Text(st.isPinned ? 'Unpin chat' : 'Pin chat'),
              onTap: () {
                Navigator.of(ctx).pop();
                chat.updateConversationState(ch.id, isPinned: !st.isPinned);
              },
            ),
            ListTile(
              leading: const Icon(Icons.star_outline_rounded),
              title: Text(
                st.isFavorite ? 'Remove from favourites' : 'Add to favourites',
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                chat.updateConversationState(ch.id, isFavorite: !st.isFavorite);
              },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_off_outlined),
              title: Text(st.isMuted ? 'Unmute alerts' : 'Mute alerts'),
              onTap: () {
                Navigator.of(ctx).pop();
                chat.updateConversationState(ch.id, isMuted: !st.isMuted);
              },
            ),
            ListTile(
              leading: const Icon(Icons.archive_outlined),
              title: Text(st.isArchived ? 'Unarchive chat' : 'Archive chat'),
              onTap: () {
                Navigator.of(ctx).pop();
                chat.updateConversationState(ch.id, isArchived: !st.isArchived);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Opens a bottom sheet letting the user pick and persist a chat wallpaper theme for `ch`.
  void _openWallpaperSheet(ChatService chat, ChatChannelModel ch) {
    // Tuple format: (themeKey, displayLabel, swatchColor).
    const themes = [
      ('default', 'Default Sand', Color(0xFFEFEAE2)),
      ('midnight', 'Midnight Slate', Color(0xFF1E293B)),
      ('emerald', 'Emerald Forest', Color(0xFF008069)),
      ('indigo', 'Royal Indigo', Color(0xFF4F46E5)),
      ('sunset', 'Warm Sunset', Color(0xFFEA580C)),
    ];
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Chat Wallpaper Theme',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            ...themes.map((item) {
              final selected = ch.userState.chatTheme == item.$1;
              return ListTile(
                leading: CircleAvatar(backgroundColor: item.$3, radius: 12),
                title: Text(item.$2),
                trailing: selected
                    ? const Icon(Icons.check_rounded, color: AppColors.accentEmerald)
                    : null,
                onTap: () {
                  Navigator.of(ctx).pop();
                  chat.updateConversationState(ch.id, chatTheme: item.$1);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  /// Schedules auto-selection of `widget.initialChannelId` after the first frame.
  @override
  void initState() {
    super.initState();
    final targetId = widget.initialChannelId;
    if (targetId != null && targetId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _trySelectInitialChannel(targetId),
      );
    }
  }

  /// Synchronizes desktop rail, mobile bottom nav, and section chip indices from string targets.
  void _navigateToSectionString(String target) {
    setState(() {
      switch (target) {
        case 'home':
          _desktopNavIndex = 0;
          _mobileNavIndex = 0;
          _sectionIndex = 10;
          break;
        case 'messages':
          _desktopNavIndex = 1;
          _mobileNavIndex = 0;
          _sectionIndex = 0;
          break;
        case 'updates':
          _desktopNavIndex = 2;
          _mobileNavIndex = 0;
          _sectionIndex = 12;
          break;
        case 'spaces':
          _desktopNavIndex = 3;
          _desktopSpaceChatOpen = false;
          _mobileNavIndex = 0;
          _sectionIndex = 5;
          break;
        case 'calls':
          _desktopNavIndex = 4;
          _mobileNavIndex = 1;
          break;
        case 'saved':
          _desktopNavIndex = 5;
          _mobileNavIndex = 0;
          _sectionIndex = 4;
          break;
        case 'events':
          _desktopNavIndex = 6;
          _mobileNavIndex = 0;
          _sectionIndex = 6;
          break;
        case 'discover':
          _desktopNavIndex = 7;
          _mobileNavIndex = 2;
          break;
        case 'files':
          _desktopNavIndex = 8;
          _mobileNavIndex = 0;
          _sectionIndex = 7;
          break;
        case 'alerts':
          _desktopNavIndex = 9;
          _mobileNavIndex = 0;
          _sectionIndex = 8;
          break;
        case 'search':
          _desktopNavIndex = 10;
          _mobileNavIndex = 3;
          break;
        case 'circle_me':
          _desktopNavIndex = 11;
          _mobileNavIndex = 4;
          break;
      }
    });
  }

  /// Attempts once to locate and select `channelId` after initial room lists load.
  void _trySelectInitialChannel(String channelId) {
    if (_appliedInitialChannel || !mounted) return;
    final chat = ref.read(chatServiceProvider);
    final match = [
      ...chat.channels,
      ...chat.directChats,
      ...?chat.selectedCommunity?.channels,
    ].where((c) => c.id == channelId).firstOrNull;
    if (match != null) {
      _appliedInitialChannel = true;
      chat.selectChannel(match);
      setState(() {
        _sectionIndex = 0;
        _mobileNavIndex = 0;
        // Route Space channels to the Spaces rail tab (3) and standard rooms to Messages (1).
        _desktopNavIndex = match.communityId != null ? 3 : 1;
        _desktopSpaceChatOpen = match.communityId != null;
      });
    }
  }

  /// Selects a channel or DM by `channelId` and switches the layout to its thread view.
  void _selectChannelById(String channelId) {
    final chat = ref.read(chatServiceProvider);
    final match = [
      ...chat.channels,
      ...chat.directChats,
      ...?chat.selectedCommunity?.channels,
    ].where((c) => c.id == channelId).firstOrNull;
    if (match != null) {
      chat.selectChannel(match);
      setState(() {
        _sectionIndex = 0;
        _mobileNavIndex = 0;
        _desktopNavIndex = match.communityId != null ? 3 : 1;
        _desktopSpaceChatOpen = match.communityId != null;
      });
    }
  }

  /// Cancels active timers and releases text editing and scroll controllers.
  @override
  void dispose() {
    _typingStopTimer?.cancel();
    _messageController.dispose();
    _searchController.dispose();
    _desktopSidebarSearchCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Saves draft text per channel and broadcasts a debounced typing indicator.
  void _onComposerChanged(ChatService chat, String value) {
    final channelId = chat.currentChannel?.id;
    if (channelId == null) return;
    chat.saveDraft(channelId, value, replyToId: _replyingTo?.id);
    chat.emitTyping(value.trim().isNotEmpty);
    // Automatically clear the typing status after 2 seconds without further keystrokes.
    _typingStopTimer?.cancel();
    if (value.trim().isNotEmpty) {
      _typingStopTimer = Timer(const Duration(seconds: 2), () {
        chat.emitTyping(false);
      });
    }
  }

  /// Submits either an edited message or a new message/reply from the composer.
  void _handleSubmitMessage(ChatService chat) {
    final raw = _messageController.text.trim();
    if (raw.isEmpty) return;

    // When editing a message, preserve any leading reply-tag prefix captured at edit start.
    if (_editingMessage != null) {
      final updatedText = _editReplyPrefix.isNotEmpty
          ? '$_editReplyPrefix$raw'
          : raw;
      chat.editMessage(_editingMessage!.id, updatedText);
      setState(() {
        _editingMessage = null;
        _editReplyPrefix = '';
      });
      _messageController.clear();
      return;
    }

    // Send a new message with optional reply reference, then reset composer UI toggles.
    final replyId = _replyingTo?.id;
    chat.sendMessage(raw, replyToId: replyId);
    setState(() {
      _replyingTo = null;
      _showEmojiStrip = false;
    });
    _messageController.clear();
    _typingStopTimer?.cancel();

    // Scroll to the newest message once the frame lays out the inserted bubble.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Starts or joins an audio/video call on `channel`, showing a `SnackBar` on error.
  Future<void> _openStartCall(
    ChatService chat,
    ChatChannelModel? channel, {
    required bool isVideo,
  }) async {
    if (channel == null) return;
    final err = await chat.startOrJoinCall(channel: channel, isVideo: isVideo);
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  /// Opens a fullscreen zoomable dialog to preview an image attachment from `resolvedUrl`.
  void _openImagePreviewDialog(
    String resolvedUrl,
    String title,
    Map<String, String> headers,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: Image.network(
                  resolvedUrl,
                  headers: headers.isEmpty ? null : headers,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Text(
                    'Unable to load image.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: SafeArea(
                child: IconButton.filled(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Renders an audio player, tappable image thumbnail, or external file card for `msg`.
  Widget _buildMessageAttachment(
    BuildContext context,
    ChatService chat,
    ChatMessageModel msg,
    bool isMe,
  ) {
    final resolvedUrl = chat.resolveMediaUrl(msg.fileUrl);
    if (resolvedUrl == null || resolvedUrl.isEmpty) {
      return const SizedBox.shrink();
    }

    // Detect voice notes and audio clips from message type, file type, or extension.
    final isAudio =
        msg.messageType.toUpperCase() == 'AUDIO' ||
        (msg.fileType ?? '').toUpperCase() == 'AUDIO' ||
        RegExp(
          r'\.(wav|webm|m4a|mp3|ogg|aac)(\?|$)',
          caseSensitive: false,
        ).hasMatch(msg.fileName ?? resolvedUrl);

    if (isAudio) {
      return FlutterVoiceNotePlayer(
        chat: chat,
        fileUrl: resolvedUrl,
        isMe: isMe,
      );
    }

    // Detect image attachments so they render inline with a fullscreen preview tap target.
    final isImage =
        (msg.fileType ?? '').toUpperCase() == 'IMAGE' ||
        RegExp(
          r'\.(jpg|jpeg|png|webp|gif|heic|heif)(\?|$)',
          caseSensitive: false,
        ).hasMatch(msg.fileName ?? resolvedUrl);

    if (isImage) {
      final headers = chat.mediaAuthHeaders;
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: GestureDetector(
          onTap: () => _openImagePreviewDialog(
            resolvedUrl,
            msg.fileName ?? 'Photo',
            headers,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 260,
                maxHeight: 240,
                minHeight: 110,
              ),
              child: Image.network(
                resolvedUrl,
                headers: headers.isEmpty ? null : headers,
                fit: BoxFit.cover,
                // Show a placeholder spinner while the network image streams in.
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Container(
                    width: 220,
                    height: 140,
                    color: isMe
                        ? Colors.white.withValues(alpha: 0.14)
                        : AppColors.inputFill,
                    alignment: Alignment.center,
                    child: const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },
                // Fall back to a compact broken-image card if the media request fails.
                errorBuilder: (context, _, _) => Container(
                  width: 220,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isMe
                        ? Colors.white.withValues(alpha: 0.14)
                        : AppColors.inputFill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.broken_image_outlined,
                        size: 20,
                        color: isMe
                            ? Colors.white70
                            : AppColors.textMuted(context),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          msg.fileName ?? 'Image unavailable',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isMe
                                ? Colors.white
                                : AppColors.textMain(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Fallback for non-media files (PDFs, docs, archives): open via external browser/viewer.
    final openUrl = chat.resolveMediaUrlWithToken(msg.fileUrl) ?? resolvedUrl;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => openExternalUrlSafely(
          context,
          openUrl,
          label: msg.fileName ?? 'Attachment',
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isMe
                ? Colors.white.withValues(alpha: 0.14)
                : AppColors.inputFill,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.insert_drive_file_rounded,
                size: 16,
                color: isMe ? Colors.white : AppColors.accentEmerald,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  msg.fileName ?? 'Attachment',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isMe ? Colors.white : AppColors.textMain(context),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.open_in_new_rounded,
                size: 13,
                color: isMe ? Colors.white70 : AppColors.textMuted(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Shows a dialog to create a new campus channel with inline validation and error handling.
  Future<void> _openCreateChannelDialog(ChatService chat) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String? err;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Create Campus Channel',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Channel name',
                  hintText: 'e.g. ml-study-group',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Topic (optional)',
                  hintText: 'Notes, deadlines & discussions',
                ),
              ),
              if (err != null) ...[
                const SizedBox(height: 10),
                Text(
                  err!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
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
                      if (nameCtrl.text.trim().isEmpty) return;
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      final error = await chat.createChannel(
                        nameCtrl.text,
                        description: descCtrl.text,
                      );
                      // Guard against async completion after the dialog was dismissed.
                      if (!ctx.mounted) return;
                      if (error == null) {
                        Navigator.of(ctx).pop();
                        setState(() => _sectionIndex = 0);
                      } else {
                        setDialogState(() {
                          saving = false;
                          err = error;
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Create'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  /// Shows a dialog to start a direct message by `@username` or campus email.
  Future<void> _openAddFriendDialog(ChatService chat) async {
    final emailCtrl = TextEditingController();
    String? err;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Start Direct Message',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.text,
                decoration: const InputDecoration(
                  labelText: '@username or campus email',
                  hintText: '@aarav or peer@campus.edu.in',
                ),
              ),
              if (err != null) ...[
                const SizedBox(height: 10),
                Text(
                  err!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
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
                      if (emailCtrl.text.trim().isEmpty) return;
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      final error = await chat.startDirectChat(emailCtrl.text);
                      // Switch to the active thread view once the DM room is created/resolved.
                      if (!ctx.mounted) return;
                      if (error == null) {
                        Navigator.of(ctx).pop();
                        setState(() => _sectionIndex = 0);
                      } else {
                        setDialogState(() {
                          saving = false;
                          err = error;
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Start Chat'),
            ),
          ],
        ),
      ),
    );
    emailCtrl.dispose();
  }

  /// Opens a picker listing other DMs and channels to forward `msg` into.
  Future<void> _openForwardDialog(
    ChatService chat,
    ChatMessageModel msg,
  ) async {
    // Exclude the currently open channel from forward targets.
    final targets = [
      ...chat.directChats,
      ...chat.channels,
    ].where((c) => c.id != chat.currentChannel?.id).toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Forward message to…',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 340,
          child: targets.isEmpty
              ? const Text('No other channels or direct chats available.')
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: targets.length,
                    itemBuilder: (_, idx) {
                      final target = targets[idx];
                      return ListTile(
                        leading: Icon(
                          target.isDirect
                              ? Icons.person_rounded
                              : Icons.tag_rounded,
                          size: 18,
                        ),
                        title: Text(
                          target.isDirect
                              ? target.displayTitle
                              : '#${target.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Text(
                          'Forward',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.accentEmerald,
                          ),
                        ),
                        onTap: () async {
                          Navigator.of(ctx).pop();
                          final err = await chat.forwardMessage(
                            msg.id,
                            target.id,
                          );
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(err ?? 'Message forwarded')),
                          );
                        },
                      );
                    },
                  ),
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
  }

  /// Opens a bottom sheet with quick emoji reactions and message actions for `msg`.
  void _openMessageActions(ChatService chat, ChatMessageModel msg, bool isMe) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final pinned = msg.isPinned || chat.isPinned(msg.id);
        final saved = msg.isSaved;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Quick-reaction emoji strip across the top of the sheet.
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _quickReactions.map((emoji) {
                    return InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        chat.toggleReaction(msg.id, emoji);
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.inputFill,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 20),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const Divider(height: 24),
                if (!msg.isDeleted)
                  ListTile(
                    leading: const Icon(Icons.reply_rounded),
                    title: const Text('Reply with quote'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      setState(() {
                        _editingMessage = null;
                        _replyingTo = msg;
                      });
                    },
                  ),
                // Threaded replies are available in channels (not 1:1 DMs).
                if (!msg.isDeleted &&
                    chat.currentChannel != null &&
                    !chat.currentChannel!.isDirect)
                  ListTile(
                    leading: const Icon(Icons.forum_outlined),
                    title: const Text('Reply in thread'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      final snippet = parseReplyPayload(msg.content).body;
                      final title = snippet.trim().isNotEmpty
                          ? (snippet.length > 44
                                ? '${snippet.substring(0, 44)}...'
                                : snippet)
                          : 'Message thread';
                      unawaited(
                        chat
                            .createOrOpenThread(
                              channelId: chat.currentChannel!.id,
                              title: title,
                              parentMessageId: msg.id,
                            )
                            .then((thr) {
                              if (!mounted || thr == null) return;
                              // On narrow screens, present the thread in a modal bottom sheet;
                              // wider screens render the inline right-hand ThreadDrawerPanel.
                              if (MediaQuery.of(context).size.width < 960) {
                                _openMobileThreadSheet(chat, thr);
                              }
                            }),
                      );
                    },
                  ),
                if (!msg.isDeleted)
                  ListTile(
                    leading: Icon(
                      pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
                    ),
                    title: Text(pinned ? 'Unpin from channel' : 'Pin message'),
                    onTap: () {
                      chat.togglePin(msg.id);
                      Navigator.of(ctx).pop();
                    },
                  ),
                if (!msg.isDeleted)
                  ListTile(
                    leading: Icon(
                      saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_outline_rounded,
                    ),
                    title: Text(saved ? 'Remove bookmark' : 'Save bookmark'),
                    onTap: () {
                      chat.toggleSave(msg.id);
                      Navigator.of(ctx).pop();
                    },
                  ),
                if (!msg.isDeleted)
                  ListTile(
                    leading: const Icon(Icons.forward_rounded),
                    title: const Text('Forward message'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _openForwardDialog(chat, msg);
                    },
                  ),
                if (!msg.isDeleted)
                  ListTile(
                    leading: const Icon(Icons.copy_rounded),
                    title: const Text('Copy text'),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: msg.content));
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Copied message to clipboard'),
                        ),
                      );
                    },
                  ),
                // Sender-only edit action: separate any leading reply header into `_editReplyPrefix`.
                if (isMe && !msg.isDeleted)
                  ListTile(
                    leading: const Icon(Icons.edit_rounded),
                    title: const Text('Edit message'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      final parsedEdit = parseReplyPayload(msg.content);
                      var replyPrefix = '';
                      // Preserve the encoded quote marker so editing only touches the reply body.
                      if (msg.content.startsWith('[[reply:') &&
                          parsedEdit.reply != null) {
                        final closeIdx = msg.content.indexOf(']]');
                        if (closeIdx != -1) {
                          replyPrefix = '${msg.content.substring(0, closeIdx + 2)}\n';
                        }
                      }
                      setState(() {
                        _replyingTo = null;
                        _editingMessage = msg;
                        _editReplyPrefix = replyPrefix;
                        _messageController.text = parsedEdit.body;
                        _messageController.selection = TextSelection.fromPosition(
                          TextPosition(offset: _messageController.text.length),
                        );
                      });
                    },
                  ),
                if (isMe && !msg.isDeleted)
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.error,
                    ),
                    title: const Text(
                      'Delete message',
                      style: TextStyle(color: AppColors.error),
                    ),
                    onTap: () {
                      chat.deleteMessage(msg.id);
                      Navigator.of(ctx).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Presents `ThreadDrawerPanel` inside a 72%-height bottom sheet for narrow viewports.
  void _openMobileThreadSheet(ChatService chat, ChatThreadModel thread) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => ListenableBuilder(
        listenable: chat,
        builder: (_, _) => SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.72,
          child: ThreadDrawerPanel(
            chat: chat,
            thread: thread,
            onClose: () {
              chat.closeThread();
              Navigator.of(ctx).pop();
            },
          ),
        ),
      ),
    );
  }

  /// Opens `thread` in `ChatService` and opens a bottom sheet if width is under 960px.
  void _openThreadForViewport(ChatService chat, ChatThreadModel thread) {
    unawaited(chat.openThread(thread));
    if (MediaQuery.of(context).size.width < 960) {
      _openMobileThreadSheet(chat, thread);
    }
  }

  /// Builds the responsive chat workspace, syncing drafts/read state and call overlays.
  @override
  Widget build(BuildContext context) {
    // Watch Riverpod chat and auth state so UI updates on incoming messages or login changes.
    final chat = ref.watch(chatServiceProvider);
    final currentUser = ref.watch(authControllerProvider).valueOrNull;
    final effectiveUserId = currentUser?.id ?? chat.circleMe?.userId;
    final activeChannel = chat.currentChannel;

    // Restore any unsent draft text into the composer when switching channels.
    if (activeChannel != null && activeChannel.id != _lastChannelId) {
      _lastChannelId = activeChannel.id;
      final savedDraft = chat.draftForChannel(activeChannel.id);
      if (savedDraft.isNotEmpty && _messageController.text != savedDraft) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _messageController.text = savedDraft;
          _messageController.selection = TextSelection.fromPosition(
            TextPosition(offset: savedDraft.length),
          );
        });
      }
    }

    // Mark the newest incoming message from another user as read post-frame (once per ID).
    if (chat.messages.isNotEmpty) {
      final latestIncoming = chat.messages.reversed
          .where((m) => !m.isDeleted && m.senderId != currentUser?.id)
          .firstOrNull;
      if (latestIncoming != null && latestIncoming.id != _lastMarkedReadId) {
        _lastMarkedReadId = latestIncoming.id;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) chat.markRead(latestIncoming.id);
        });
      }
    }

    // Retry deep-link channel selection once rooms finish loading asynchronously.
    final targetChannelId = widget.initialChannelId;
    if (targetChannelId != null &&
        targetChannelId.isNotEmpty &&
        !_appliedInitialChannel &&
        (chat.channels.isNotEmpty || chat.directChats.isNotEmpty)) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _trySelectInitialChannel(targetChannelId),
      );
    }

    // Apply in-thread pinned filter and keyword search query before rendering messages.
    final query = _searchController.text.trim().toLowerCase();
    final filteredMessages = chat.messages.where((msg) {
      if (_showPinnedOnly && !(msg.isPinned || chat.isPinned(msg.id))) {
        return false;
      }
      if (query.isEmpty) return true;
      return msg.content.toLowerCase().contains(query) ||
          msg.sender.fullName.toLowerCase().contains(query);
    }).toList();

    return Stack(
      children: [
        // Responsive breakpoint: desktop multi-pane layout at width >= 900, mobile layout below.
        LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 900;
            if (isDesktop) {
              return _buildDesktopScaffold(
                context,
                chat,
                activeChannel,
                effectiveUserId,
                filteredMessages,
              );
            }
            return _buildMobileScaffold(
              context,
              chat,
              activeChannel,
              effectiveUserId,
              filteredMessages,
            );
          },
        ),
        // Floating overlays for active call room (expanded) or minimized call dock pill.
        if (chat.focusedCall != null && !chat.isCallMinimized)
          AdaptiveCallOverlay(chat: chat),
        if (chat.focusedCall != null && chat.isCallMinimized)
          FloatingCallDock(chat: chat),
      ],
    );
  }

  /// Renders banners for incoming calls and active calls running on another user device.
  Widget _buildCrossDeviceAndIncomingBanner(ChatService chat) {
    final invite = chat.incomingCall;
    // Filter out remote call sessions already joined on this device.
    final remoteOnly = chat.availableRemoteCalls.where((remote) {
      return !chat.activeCalls.any(
        (local) =>
            local.sessionId == remote.id || local.channelId == remote.channelId,
      );
    }).toList();

    if (invite == null && remoteOnly.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Incoming call prompt with Decline / Answer actions.
        if (invite != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1B4B),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.ring_volume_rounded,
                  color: Colors.greenAccent,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Incoming ${invite.isVideo ? "video" : "audio"} call from ${invite.callerName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: chat.rejectIncomingCall,
                  child: const Text(
                    'Decline',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                ),
                FilledButton(
                  onPressed: () => unawaited(chat.acceptIncomingCall()),
                  child: const Text('Answer'),
                ),
              ],
            ),
          ),
        // Cross-device call handoff banner allowing Join or Transfer Here.
        if (remoteOnly.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.pastelPeriwinkle(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                const Icon(
                  Icons.devices_rounded,
                  size: 16,
                  color: AppColors.accentEmerald,
                ),
                Text(
                  'Ongoing call on another device (${remoteOnly.first.isDirect ? "Direct" : "#${remoteOnly.first.channelName}"})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMain(context),
                  ),
                ),
                OutlinedButton(
                  onPressed: () =>
                      unawaited(chat.joinRemoteSession(remoteOnly.first)),
                  child: const Text('Join'),
                ),
                FilledButton(
                  onPressed: () =>
                      unawaited(chat.transferCallHere(remoteOnly.first)),
                  child: const Text('Transfer Here'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Builds the multi-pane desktop workspace (`width >= 900`) with rail, sidebar, thread, and right drawer.
  Widget _buildDesktopScaffold(
    BuildContext context,
    ChatService chat,
    ChatChannelModel? activeChannel,
    String? currentUserId,
    List<ChatMessageModel> filteredMessages,
  ) {
    final presenceStatus = chat.effectivePresenceStatus;
    final presenceText = chat.circleMe?.presence.customText;

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: SafeArea(
        child: Row(
          children: [
            // Far-left NavigationRail wrapped in a scroll container so 12 items never overflow short windows.
            LayoutBuilder(
              builder: (context, railConstraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: railConstraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: NavigationRail(
                        minWidth: 68,
                        selectedIndex: _desktopNavIndex,
                        onDestinationSelected: (idx) => setState(() {
                          _desktopNavIndex = idx;
                          if (idx == 3) {
                            _desktopSpaceChatOpen = false;
                          }
                        }),
                        labelType: NavigationRailLabelType.all,
                        backgroundColor: AppColors.card(context),
                        // Top rail controls: back-to-dashboard shortcut and emerald brand mark.
                        leading: Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 10),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Tooltip(
                                message: 'Back to Dashboard',
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => Navigator.of(context).maybePop(),
                                  child: Container(
                                    width: 56,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.pastelPeriwinkle(
                                        context,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppColors.cardBorder(context),
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.arrow_back_rounded,
                                          size: 17,
                                          color: AppColors.textMain(context),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Home',
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textMain(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppColors.accentEmerald,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.hub_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Bottom rail presence status chip linking to Circle Me settings (index 11).
                        trailing: Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 14),
                          child: CirclePresenceChip(
                            status: presenceStatus,
                            customText: presenceText,
                            onTap: () =>
                                setState(() => _desktopNavIndex = 11),
                          ),
                        ),
                        destinations: [
                          const NavigationRailDestination(
                            icon: Icon(Icons.home_outlined),
                            selectedIcon: Icon(Icons.home_rounded),
                            label: Text('Home'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.chat_bubble_outline_rounded),
                            selectedIcon: Icon(Icons.chat_bubble_rounded),
                            label: Text('Messages'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.auto_awesome_outlined),
                            selectedIcon: Icon(Icons.auto_awesome_rounded),
                            label: Text('Updates'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.hub_outlined),
                            selectedIcon: Icon(Icons.hub_rounded),
                            label: Text('Spaces'),
                          ),
                          NavigationRailDestination(
                            icon: Badge(
                              isLabelVisible: chat.activeCalls.isNotEmpty,
                              label: Text('${chat.activeCalls.length}'),
                              child: const Icon(Icons.video_call_outlined),
                            ),
                            selectedIcon: const Icon(Icons.video_call_rounded),
                            label: const Text('Calls'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.bookmark_outline_rounded),
                            selectedIcon: Icon(Icons.bookmark_rounded),
                            label: Text('Saved'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.event_outlined),
                            selectedIcon: Icon(Icons.event_rounded),
                            label: Text('Events'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.explore_outlined),
                            selectedIcon: Icon(Icons.explore_rounded),
                            label: Text('Discover'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.folder_open_outlined),
                            selectedIcon: Icon(Icons.folder_open_rounded),
                            label: Text('Files'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.notifications_none_rounded),
                            selectedIcon: Icon(Icons.notifications_rounded),
                            label: Text('Alerts'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.search_rounded),
                            selectedIcon: Icon(Icons.search_rounded),
                            label: Text('Search'),
                          ),
                          const NavigationRailDestination(
                            icon: Icon(Icons.tune_rounded),
                            selectedIcon: Icon(Icons.tune_rounded),
                            label: Text('Circle Me'),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            VerticalDivider(width: 1, color: AppColors.cardBorder(context)),
            // Middle sidebar: Inbox channel/DM list (tab 1) or Space channel list (tab 3).
            if (_desktopNavIndex == 1) ...[
              Material(
                color: AppColors.card(context),
                child: SizedBox(
                  width: 268,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Northstar Circle',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'New channel',
                              icon: const Icon(
                                Icons.add_comment_outlined,
                                size: 20,
                              ),
                              onPressed: () => _openCreateChannelDialog(chat),
                            ),
                            IconButton(
                              tooltip: 'New direct chat',
                              icon: const Icon(
                                Icons.person_add_alt_1_rounded,
                                size: 20,
                              ),
                              onPressed: () => _openAddFriendDialog(chat),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: AppColors.cardBorder(context)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                        child: TextField(
                          controller: _desktopSidebarSearchCtrl,
                          onChanged: (v) => setState(
                            () => _desktopSidebarQuery = v.trim().toLowerCase(),
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Search chats or peers...',
                            prefixIcon: const Icon(Icons.search_rounded, size: 17),
                            suffixIcon: _desktopSidebarQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close_rounded, size: 15),
                                    onPressed: () {
                                      _desktopSidebarSearchCtrl.clear();
                                      setState(() => _desktopSidebarQuery = '');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: AppColors.bg(context),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.cardBorder(context),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Filter pills (`All`, `Unread`, `Fav`, `Archived`) for the desktop Inbox sidebar.
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final item in const [
                              ('all', 'All'),
                              ('unread', 'Unread'),
                              ('favorites', 'Fav'),
                              ('archived', 'Archived'),
                            ])
                              InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () =>
                                    setState(() => _inboxFilter = item.$1),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _inboxFilter == item.$1
                                        ? AppColors.accentEmerald.withValues(
                                            alpha: 0.16,
                                          )
                                        : AppColors.bg(context),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: _inboxFilter == item.$1
                                          ? AppColors.accentEmerald
                                          : AppColors.cardBorder(context),
                                    ),
                                  ),
                                  child: Text(
                                    item.$2,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: _inboxFilter == item.$1
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: _inboxFilter == item.$1
                                          ? AppColors.accentEmerald
                                          : AppColors.textMuted(context),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Builder(
                          builder: (ctx) {
                            // Combine active inbox chip filter with the sidebar search query.
                            final q = _desktopSidebarQuery;
                            final visibleChannels = chat.channels
                                .where(_matchesInboxFilter)
                                .where(
                                  (c) =>
                                      q.isEmpty ||
                                      c.name.toLowerCase().contains(q),
                                )
                                .toList();
                            final visibleDirects = chat.directChats
                                .where(_matchesInboxFilter)
                                .where(
                                  (d) =>
                                      q.isEmpty ||
                                      d.displayTitle.toLowerCase().contains(q),
                                )
                                .toList();
                            return ListView(
                              padding: const EdgeInsets.all(12),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    'Channels (${visibleChannels.length})',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textMuted(context),
                                    ),
                                  ),
                                ),
                                ...visibleChannels.map((ch) {
                                  final selected = ch.id == activeChannel?.id;
                                  return ListTile(
                                    key: ValueKey('desk-ch-${ch.id}'),
                                    dense: true,
                                    selected: selected,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    leading: const Icon(
                                      Icons.tag_rounded,
                                      size: 17,
                                    ),
                                    title: Text(
                                      ch.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (ch.userState.isPinned)
                                          const Icon(
                                            Icons.push_pin_rounded,
                                            size: 13,
                                            color: AppColors.accentEmerald,
                                          ),
                                        if (ch.unreadCount > 0 && !selected)
                                          Container(
                                            margin:
                                                const EdgeInsets.only(left: 4),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.accentEmerald,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '${ch.unreadCount}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    onTap: () => chat.selectChannel(ch),
                                    onLongPress: () =>
                                        _openConversationStateSheet(chat, ch),
                                  );
                                }),
                                const SizedBox(height: 14),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    'Directs (${visibleDirects.length})',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textMuted(context),
                                    ),
                                  ),
                                ),
                                ...visibleDirects.map((dm) {
                                  final selected = dm.id == activeChannel?.id;
                                  return ListTile(
                                    key: ValueKey('desk-dm-${dm.id}'),
                                    dense: true,
                                    selected: selected,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    leading: CircleAvatarWidget(
                                      avatarUrl: dm.friend?.avatarUrl,
                                      name: dm.displayTitle,
                                      size: 30,
                                    ),
                                    title: Text(
                                      dm.displayTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (dm.userState.isPinned)
                                          const Icon(
                                            Icons.push_pin_rounded,
                                            size: 13,
                                            color: AppColors.accentEmerald,
                                          ),
                                        if (dm.unreadCount > 0 && !selected)
                                          Container(
                                            margin:
                                                const EdgeInsets.only(left: 4),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.accentEmerald,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '${dm.unreadCount}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    onTap: () => chat.selectChannel(dm),
                                    onLongPress: () =>
                                        _openConversationStateSheet(chat, dm),
                                  );
                                }),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              VerticalDivider(width: 1, color: AppColors.cardBorder(context)),
            ] else if (_desktopNavIndex == 3) ...[
              _buildDesktopSpacesSidebar(context, chat),
              VerticalDivider(width: 1, color: AppColors.cardBorder(context)),
            ],
            // Main center workspace: renders the selected rail panel or the active chat column.
            Expanded(
              child: _desktopNavIndex == 0
                  ? CircleHomePanel(
                      chat: chat,
                      onNavigateSection: _navigateToSectionString,
                      onOpenChannelId: _selectChannelById,
                    )
                  : _desktopNavIndex == 2
                  ? CircleUpdatesPanel(chat: chat)
                  : (_desktopNavIndex == 3 && !_desktopSpaceChatOpen)
                  ? NorthstarCommunitiesWorkbench(
                      chat: chat,
                      currentUserId: currentUserId,
                      onOpenChannel: (ch) {
                        chat.selectChannel(ch);
                        setState(() {
                          if (ch.communityId != null) {
                            _desktopNavIndex = 3;
                            _desktopSpaceChatOpen = true;
                          } else {
                            _desktopNavIndex = 1;
                            _desktopSpaceChatOpen = false;
                          }
                        });
                      },
                    )
                  : _desktopNavIndex == 4
                  ? CircleCallsHubPanel(chat: chat)
                  : _desktopNavIndex == 5
                  ? CircleSavedPanel(
                      chat: chat,
                      onOpenChannelId: _selectChannelById,
                    )
                  : _desktopNavIndex == 6
                  ? CircleEventsAndMcpPanel(
                      chat: chat,
                      onOpenChannelId: _selectChannelById,
                    )
                  : _desktopNavIndex == 7
                  ? CircleDiscoverPanel(
                      chat: chat,
                      onOpenedConversation: () =>
                          setState(() => _desktopNavIndex = 1),
                    )
                  : _desktopNavIndex == 8
                  ? CircleFilesPanel(chat: chat)
                  : _desktopNavIndex == 9
                  ? CircleAlertsPanel(chat: chat)
                  : _desktopNavIndex == 10
                  ? CircleSearchPanel(
                      chat: chat,
                      onOpenChannelId: _selectChannelById,
                    )
                  : _desktopNavIndex == 11
                  ? CircleProfilePrivacyPanel(chat: chat)
                  // Fallback branch (`_desktopNavIndex == 1` or open Space chat): active room header + thread.
                  : Column(
                      children: [
                        Container(
                          height: 58,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: AppColors.card(context),
                            border: Border(
                              bottom: BorderSide(
                                color: AppColors.cardBorder(context),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              if (activeChannel != null &&
                                  activeChannel.isDirect) ...[
                                CircleAvatarWidget(
                                  avatarUrl: activeChannel.friend?.avatarUrl,
                                  name: activeChannel.displayTitle,
                                  size: 32,
                                ),
                                const SizedBox(width: 10),
                              ],
                              Text(
                                activeChannel == null
                                    ? 'Campus Chat'
                                    : (activeChannel.isDirect
                                          ? activeChannel.displayTitle
                                          : '# ${activeChannel.name}'),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: chat.isConnected
                                      ? AppColors.success
                                      : AppColors.warning,
                                ),
                              ),
                              if (activeChannel?.isLocked ?? false) ...[
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.lock_rounded,
                                  size: 15,
                                  color: AppColors.error,
                                ),
                              ],
                              if ((activeChannel?.slowModeSeconds ?? 0) >
                                  0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.warning.withValues(
                                      alpha: 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Slow ${activeChannel!.slowModeSeconds}s',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.warning,
                                    ),
                                  ),
                                ),
                              ],
                              const Spacer(),
                              if (_desktopNavIndex == 3 &&
                                  _desktopSpaceChatOpen)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: OutlinedButton.icon(
                                    onPressed: () => setState(
                                      () => _desktopSpaceChatOpen = false,
                                    ),
                                    icon: const Icon(
                                      Icons.hub_outlined,
                                      size: 15,
                                    ),
                                    label: const Text('Space Hub'),
                                  ),
                                ),
                              IconButton(
                                tooltip: 'Audio call',
                                icon: const Icon(Icons.call_rounded),
                                onPressed: activeChannel == null
                                    ? null
                                    : () => _openStartCall(
                                        chat,
                                        activeChannel,
                                        isVideo: false,
                                      ),
                              ),
                              IconButton(
                                tooltip: 'Video call',
                                icon: const Icon(
                                  Icons.videocam_rounded,
                                  color: AppColors.accentEmerald,
                                ),
                                onPressed: activeChannel == null
                                    ? null
                                    : () => _openStartCall(
                                        chat,
                                        activeChannel,
                                        isVideo: true,
                                      ),
                              ),
                              IconButton(
                                tooltip: 'Search messages',
                                icon: Icon(
                                  _showSearch
                                      ? Icons.close_rounded
                                      : Icons.search_rounded,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _showSearch = !_showSearch;
                                    if (!_showSearch) _searchController.clear();
                                  });
                                },
                              ),
                              IconButton(
                                tooltip: 'Pinned messages',
                                icon: Icon(
                                  _showPinnedOnly
                                      ? Icons.push_pin_rounded
                                      : Icons.push_pin_outlined,
                                  color: _showPinnedOnly
                                      ? AppColors.accentEmerald
                                      : null,
                                ),
                                onPressed: () => setState(
                                  () => _showPinnedOnly = !_showPinnedOnly,
                                ),
                              ),
                              if (activeChannel != null)
                                IconButton(
                                  tooltip: 'Chat wallpaper theme',
                                  icon: const Icon(Icons.palette_outlined),
                                  onPressed: () =>
                                      _openWallpaperSheet(chat, activeChannel),
                                ),
                            ],
                          ),
                        ),
                        _buildCrossDeviceAndIncomingBanner(chat),
                        if (_showSearch)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                            child: TextField(
                              controller: _searchController,
                              onChanged: (_) => setState(() {}),
                              style: TextStyle(
                                color: AppColors.textMain(context),
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: true,
                                fillColor: AppColors.card(context),
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  size: 18,
                                ),
                                hintText: 'Filter messages or sender...',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(
                                    color: AppColors.cardBorder(context),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Expanded(
                          child: _buildThreadView(
                            chat,
                            currentUserId,
                            filteredMessages,
                          ),
                        ),
                      ],
                    ),
            ),
            // Rightmost context pane: open message thread drawer or live Online peers/devices sidebar.
            if ((_desktopNavIndex == 1 ||
                    (_desktopNavIndex == 3 && _desktopSpaceChatOpen)) &&
                chat.activeThread != null) ...[
              VerticalDivider(width: 1, color: AppColors.cardBorder(context)),
              SizedBox(
                width: 340,
                child: ThreadDrawerPanel(
                  chat: chat,
                  thread: chat.activeThread!,
                  onClose: chat.closeThread,
                ),
              ),
            ] else if (_desktopNavIndex == 1 ||
                (_desktopNavIndex == 3 && _desktopSpaceChatOpen)) ...[
              VerticalDivider(width: 1, color: AppColors.cardBorder(context)),
              // Default right sidebar showing online peers (tap to DM) and active device count.
              Material(
                color: AppColors.card(context),
                child: Container(
                  width: 256,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Online (${chat.onlineMembers.length})',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: chat.onlineMembers.isEmpty
                            ? Text(
                                'No peers currently online in this workspace.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textMuted(context),
                                ),
                              )
                            : ListView.builder(
                                itemCount: chat.onlineMembers.length,
                                itemBuilder: (context, idx) {
                                  final member = chat.onlineMembers[idx];
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    leading: CircleAvatar(
                                      radius: 15,
                                      backgroundColor:
                                          AppColors.primaryContainer,
                                      child: Text(
                                        member.name.isNotEmpty
                                            ? member.name[0].toUpperCase()
                                            : 'P',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      member.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      circleStatusLabel(member.status),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: circleStatusColor(member.status),
                                      ),
                                    ),
                                    onTap: () => chat.startDirectChat(
                                      '',
                                      targetUserId: member.userId,
                                    ),
                                  );
                                },
                              ),
                      ),
                      const Divider(),
                      Text(
                        '${chat.devices.length} active device(s)',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              setState(() => _desktopNavIndex = 11),
                          icon: const Icon(Icons.shield_outlined, size: 16),
                          label: const Text('Privacy & Devices'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Builds the mobile workspace (`width < 900`) with app bar, bottom nav bar, and section chips.
  Widget _buildMobileScaffold(
    BuildContext context,
    ChatService chat,
    ChatChannelModel? activeChannel,
    String? currentUserId,
    List<ChatMessageModel> filteredMessages,
  ) {
    final presenceStatus = chat.effectivePresenceStatus;
    final presenceText = chat.circleMe?.presence.customText;

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      // Compact mobile header showing room title, live connection dot, online count, and quick actions.
      appBar: AppBar(
        backgroundColor: AppColors.card(context),
        foregroundColor: AppColors.textMain(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: Navigator.of(context).canPop()
            ? IconButton(
                tooltip: 'Back to Dashboard',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        titleSpacing: Navigator.of(context).canPop() ? 4 : 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    activeChannel == null
                        ? 'Campus Chat'
                        : (activeChannel.isDirect
                              ? activeChannel.displayTitle
                              : '# ${activeChannel.name}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: chat.isConnected
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                ),
              ],
            ),
            Text(
              '${chat.onlineMembers.length} online • Northstar Circle',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: CirclePresenceChip(
              status: presenceStatus,
              customText: presenceText,
              onTap: () => setState(() => _mobileNavIndex = 4),
            ),
          ),
          if (activeChannel != null)
            IconButton(
              tooltip: 'Video call',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: const Icon(
                Icons.videocam_rounded,
                color: AppColors.accentEmerald,
                size: 21,
              ),
              onPressed: () =>
                  _openStartCall(chat, activeChannel, isVideo: true),
            ),
          IconButton(
            tooltip: 'Search messages',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            icon: Icon(
              _showSearch ? Icons.close_rounded : Icons.search_rounded,
              size: 20,
            ),
            onPressed: () {
              setState(() {
                _showSearch = !_showSearch;
                if (!_showSearch) _searchController.clear();
              });
            },
          ),
          IconButton(
            tooltip: 'Pinned messages',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            icon: Icon(
              _showPinnedOnly
                  ? Icons.push_pin_rounded
                  : Icons.push_pin_outlined,
              size: 20,
              color: _showPinnedOnly ? AppColors.accentEmerald : null,
            ),
            onPressed: () => setState(() => _showPinnedOnly = !_showPinnedOnly),
          ),
          IconButton(
            tooltip: 'New channel',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            icon: const Icon(Icons.add_comment_outlined, size: 20),
            onPressed: () => _openCreateChannelDialog(chat),
          ),
        ],
      ),
      // Five-tab primary mobile navigation bar.
      bottomNavigationBar: NavigationBar(
        height: 64,
        selectedIndex: _mobileNavIndex,
        onDestinationSelected: (idx) => setState(() => _mobileNavIndex = idx),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Inbox',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: chat.activeCalls.isNotEmpty,
              label: Text('${chat.activeCalls.length}'),
              child: const Icon(Icons.video_call_outlined),
            ),
            selectedIcon: const Icon(Icons.video_call_rounded),
            label: 'Calls',
          ),
          const NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Discover',
          ),
          const NavigationDestination(
            icon: Icon(Icons.search_rounded),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Search',
          ),
          const NavigationDestination(
            icon: Icon(Icons.tune_rounded),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Profile',
          ),
        ],
      ),
      // Top-level mobile body: switches between Calls, Discover, Search, Profile, or Inbox sections.
      body: _mobileNavIndex == 1
          ? CircleCallsHubPanel(chat: chat)
          : _mobileNavIndex == 2
          ? CircleDiscoverPanel(
              chat: chat,
              onOpenedConversation: () => setState(() {
                _mobileNavIndex = 0;
                _sectionIndex = 0;
              }),
            )
          : _mobileNavIndex == 3
          ? CircleSearchPanel(chat: chat, onOpenChannelId: _selectChannelById)
          : _mobileNavIndex == 4
          ? CircleProfilePrivacyPanel(chat: chat)
          // Inbox tab: horizontal section chips, call/error banners, search box, and active section body.
          : Column(
              children: [
                Container(
                  color: AppColors.card(context),
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _SectionChip(
                          label: 'Thread',
                          icon: Icons.chat_bubble_outline_rounded,
                          selected: _sectionIndex == 0,
                          onTap: () => setState(() => _sectionIndex = 0),
                        ),
                        const SizedBox(width: 8),
                        _SectionChip(
                          label: 'Home',
                          icon: Icons.home_outlined,
                          selected: _sectionIndex == 10,
                          onTap: () => setState(() => _sectionIndex = 10),
                        ),
                        const SizedBox(width: 8),
                        _SectionChip(
                          label: 'Updates',
                          icon: Icons.auto_awesome_outlined,
                          selected: _sectionIndex == 12,
                          onTap: () => setState(() => _sectionIndex = 12),
                        ),
                        const SizedBox(width: 8),
                        _SectionChip(
                          label: 'Channels (${chat.channels.length})',
                          icon: Icons.tag_rounded,
                          selected: _sectionIndex == 1,
                          onTap: () => setState(() => _sectionIndex = 1),
                        ),
                        const SizedBox(width: 8),
                        _SectionChip(
                          label: 'Spaces (${chat.communities.length})',
                          icon: Icons.hub_outlined,
                          selected: _sectionIndex == 5,
                          onTap: () => setState(() => _sectionIndex = 5),
                        ),
                        const SizedBox(width: 8),
                        _SectionChip(
                          label: 'Directs (${chat.directChats.length})',
                          icon: Icons.alternate_email_rounded,
                          selected: _sectionIndex == 2,
                          onTap: () => setState(() => _sectionIndex = 2),
                        ),
                        const SizedBox(width: 8),
                        _SectionChip(
                          label: 'Online (${chat.onlineMembers.length})',
                          icon: Icons.circle,
                          iconColor: AppColors.success,
                          selected: _sectionIndex == 3,
                          onTap: () => setState(() => _sectionIndex = 3),
                        ),
                        const SizedBox(width: 8),
                        _SectionChip(
                          label: 'Saved',
                          icon: Icons.bookmark_outline_rounded,
                          selected: _sectionIndex == 4,
                          onTap: () => setState(() => _sectionIndex = 4),
                        ),
                        const SizedBox(width: 8),
                        _SectionChip(
                          label: 'Events',
                          icon: Icons.event_outlined,
                          selected: _sectionIndex == 6,
                          onTap: () => setState(() => _sectionIndex = 6),
                        ),
                        const SizedBox(width: 8),
                        _SectionChip(
                          label: 'Files',
                          icon: Icons.folder_open_outlined,
                          selected: _sectionIndex == 7,
                          onTap: () => setState(() => _sectionIndex = 7),
                        ),
                        const SizedBox(width: 8),
                        _SectionChip(
                          label: 'Alerts',
                          icon: Icons.notifications_none_rounded,
                          selected: _sectionIndex == 8,
                          onTap: () => setState(() => _sectionIndex = 8),
                        ),
                      ],
                    ),
                  ),
                ),
                _buildCrossDeviceAndIncomingBanner(chat),
                if (_showSearch && _sectionIndex == 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(color: AppColors.textMain(context)),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: AppColors.card(context),
                        prefixIcon: const Icon(Icons.search_rounded, size: 18),
                        hintText: 'Filter messages or sender...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: AppColors.cardBorder(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                // Surface non-blocking ChatService connection or API errors above the active section.
                if (chat.errorMessage != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 16,
                          color: AppColors.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            chat.errorMessage!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: _buildActiveSection(
                    chat,
                    currentUserId,
                    filteredMessages,
                  ),
                ),
              ],
            ),
    );
  }

  /// Routes mobile Inbox `_sectionIndex` values (`0..12`) to the matching directory, panel, or thread.
  Widget _buildActiveSection(
    ChatService chat,
    String? currentUserId,
    List<ChatMessageModel> filteredMessages,
  ) {
    // Section 1: Campus channels directory.
    if (_sectionIndex == 1) {
      return _RoomsDirectory(
        title: 'Campus Channels',
        emptyText:
            'No campus channels yet. Tap + to create your first study group.',
        rooms: chat.channels,
        activeId: chat.currentChannel?.id,
        actionLabel: 'Create Channel',
        actionIcon: Icons.add_rounded,
        onAction: () => _openCreateChannelDialog(chat),
        onSelect: (channel) {
          chat.selectChannel(channel);
          setState(() => _sectionIndex = 0);
        },
      );
    }

    // Section 2: Direct message conversations directory.
    if (_sectionIndex == 2) {
      return _RoomsDirectory(
        title: 'Direct Messages',
        emptyText: 'No peer DMs yet. Start one by @username or from Discover.',
        rooms: chat.directChats,
        activeId: chat.currentChannel?.id,
        actionLabel: 'Add Friend',
        actionIcon: Icons.person_add_alt_1_rounded,
        onAction: () => _openAddFriendDialog(chat),
        onSelect: (channel) {
          chat.selectChannel(channel);
          setState(() => _sectionIndex = 0);
        },
      );
    }

    // Section 3: Live list of online workspace peers with quick-DM buttons.
    if (_sectionIndex == 3) {
      if (chat.onlineMembers.isEmpty) {
        return const Center(
          child: Text(
            'No peers currently online in this campus workspace.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: chat.onlineMembers.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, idx) {
          final member = chat.onlineMembers[idx];
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.primaryContainer,
                  child: Text(
                    member.name.isNotEmpty ? member.name[0].toUpperCase() : 'P',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        member.customText?.trim().isNotEmpty == true
                            ? member.customText!
                            : (member.username != null &&
                                      member.username!.isNotEmpty
                                  ? '@${member.username}'
                                  : circleStatusLabel(member.status)),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Message peer',
                  icon: const Icon(
                    Icons.send_rounded,
                    color: AppColors.accentEmerald,
                  ),
                  onPressed: () {
                    chat.startDirectChat('', targetUserId: member.userId);
                    setState(() => _sectionIndex = 0);
                  },
                ),
              ],
            ),
          );
        },
      );
    }

    // Sections 4–12: Circle utility panels (Saved, Spaces, Events, Files, Alerts, Discover, Home, Profile, Updates).
    if (_sectionIndex == 4) {
      return CircleSavedPanel(chat: chat, onOpenChannelId: _selectChannelById);
    }

    if (_sectionIndex == 5) {
      return NorthstarCommunitiesWorkbench(
        chat: chat,
        currentUserId: currentUserId,
        onOpenChannel: (ch) {
          chat.selectChannel(ch);
          setState(() => _sectionIndex = 0);
        },
      );
    }

    if (_sectionIndex == 6) {
      return CircleEventsAndMcpPanel(
        chat: chat,
        onOpenChannelId: _selectChannelById,
      );
    }

    if (_sectionIndex == 7) {
      return CircleFilesPanel(chat: chat);
    }

    if (_sectionIndex == 8) {
      return CircleAlertsPanel(chat: chat);
    }

    if (_sectionIndex == 9) {
      return CircleDiscoverPanel(
        chat: chat,
        onOpenedConversation: () => setState(() {
          _mobileNavIndex = 0;
          _sectionIndex = 0;
        }),
      );
    }

    if (_sectionIndex == 10) {
      return CircleHomePanel(
        chat: chat,
        onNavigateSection: _navigateToSectionString,
        onOpenChannelId: _selectChannelById,
      );
    }

    if (_sectionIndex == 11) {
      return CircleProfilePrivacyPanel(chat: chat);
    }

    if (_sectionIndex == 12) {
      return CircleUpdatesPanel(chat: chat);
    }

    // Default (Section 0): Active conversation message list and composer.
    return _buildThreadView(chat, currentUserId, filteredMessages);
  }

  /// Formats a message timestamp into `'Today'`, `'Yesterday'`, or `'D/M/YYYY'` for day dividers.
  String _formatDateLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(msgDay).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  /// Returns `true` when `a` and `b` fall on the same local calendar day.
  bool _isSameCalendarDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Builds the active room view: forum board, voice/stage lounge banner, message list, typing bar, and composer.
  Widget _buildThreadView(
    ChatService chat,
    String? currentUserId,
    List<ChatMessageModel> filteredMessages,
  ) {
    final activeCh = chat.currentChannel;
    // Forum channels use a dedicated threaded post board instead of linear chat bubbles.
    if (activeCh != null && activeCh.type.toUpperCase() == 'FORUM') {
      return ForumChannelBody(
        chat: chat,
        channel: activeCh,
        onOpenThread: (thr) => _openThreadForViewport(chat, thr),
      );
    }

    final typingUsers = chat.typingUsersForChannel(activeCh?.id);
    final isVoiceOrStage = activeCh != null &&
        (activeCh.type.toUpperCase() == 'VOICE' ||
            activeCh.type.toUpperCase() == 'STAGE');

    return Column(
      children: [
        // Show a LiveKit join lounge card at the top of VOICE or STAGE channels.
        if (isVoiceOrStage)
          Container(
            key: const ValueKey('voice-stage-lounge-card'),
            margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.accentEmerald.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.accentEmerald,
                  child: Icon(
                    activeCh.type.toUpperCase() == 'STAGE'
                        ? Icons.campaign_rounded
                        : Icons.volume_up_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            activeCh.type.toUpperCase() == 'STAGE'
                                ? 'Live Stage Room'
                                : 'Community Voice Lounge',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.accentEmerald,
                            ),
                          ),
                          if (activeCh.activeVoiceCount > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentEmerald.withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${activeCh.activeVoiceCount} live',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.accentEmerald,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        activeCh.topic ??
                            activeCh.description ??
                            'Join LiveKit audio/video or chat below.',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _openStartCall(
                    chat,
                    activeCh,
                    isVideo: activeCh.type.toUpperCase() == 'STAGE',
                  ),
                  icon: Icon(
                    activeCh.type.toUpperCase() == 'STAGE'
                        ? Icons.videocam_rounded
                        : Icons.headset_mic_rounded,
                    size: 15,
                  ),
                  label: Text(
                    activeCh.type.toUpperCase() == 'STAGE'
                        ? 'Join Stage'
                        : 'Join Voice',
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          // Message area tinted by the user's selected wallpaper theme for this channel.
          child: ColoredBox(
            color: chatWallpaperBackground(
              context,
              chat.currentChannel?.userState.chatTheme ?? 'default',
            ),
            child: chat.isLoadingMessages
                ? const Center(child: CircularProgressIndicator())
                : filteredMessages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(
                            Icons.forum_outlined,
                            color: AppColors.primary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          chat.currentChannel == null
                              ? 'Pick a channel or start a DM'
                              : 'No messages here yet',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Long-press any message to reply, react, pin, bookmark, forward, edit, or delete.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  itemCount:
                      filteredMessages.length + (chat.hasMoreMessages ? 1 : 0),
                  itemBuilder: (context, rawIdx) {
                    // Index 0 renders the pagination button when older history is available on the server.
                    if (chat.hasMoreMessages && rawIdx == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Center(
                          child: OutlinedButton.icon(
                            onPressed: chat.isLoadingOlder
                                ? null
                                : () => unawaited(chat.loadOlderMessages()),
                            icon: chat.isLoadingOlder
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.keyboard_arrow_up_rounded,
                                    size: 16,
                                  ),
                            label: Text(
                              chat.isLoadingOlder
                                  ? 'Loading older…'
                                  : 'Load older messages',
                            ),
                          ),
                        ),
                      );
                    }

                    // Shift raw ListView index by 1 when the "Load older" button occupies index 0.
                    final idx = chat.hasMoreMessages ? rawIdx - 1 : rawIdx;
                    final msg = filteredMessages[idx];
                    final isMe =
                        currentUserId != null && msg.senderId == currentUserId;
                    final parsed = parseReplyPayload(msg.content);
                    final isPinned = msg.isPinned || chat.isPinned(msg.id);
                    final showDateChip =
                        idx == 0 ||
                        !_isSameCalendarDay(
                          filteredMessages[idx - 1].createdAt,
                          msg.createdAt,
                        );

                    // Render either a deleted-message tombstone or an interactive message bubble.
                    final Widget messageWidget = msg.isDeleted
                        ? Align(
                            alignment: isMe
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.card(context)
                                    .withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppColors.cardBorder(context),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.block_rounded,
                                    size: 13,
                                    color: AppColors.textMuted(context),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'This message was deleted',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      color: AppColors.textMuted(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        // Support both touch long-press and desktop right-click to open message actions.
                        : GestureDetector(
                            onLongPress: () =>
                                _openMessageActions(chat, msg, isMe),
                            onSecondaryTapUp: (_) =>
                                _openMessageActions(chat, msg, isMe),
                            child: Align(
                              alignment: isMe
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (!isMe) ...[
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        right: 8,
                                        bottom: 6,
                                      ),
                                      child: CircleAvatarWidget(
                                        avatarUrl:
                                            msg.sender.avatarUrl ??
                                            (chat.currentChannel?.isDirect ==
                                                    true
                                                ? chat
                                                      .currentChannel
                                                      ?.friend
                                                      ?.avatarUrl
                                                : null),
                                        name: msg.sender.fullName,
                                        size: 28,
                                      ),
                                    ),
                                  ],
                                  Flexible(
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth:
                                            MediaQuery.of(context).size.width *
                                            0.72,
                                      ),
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 5,
                                  ),
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    10,
                                    14,
                                    10,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: isMe
                                        ? const LinearGradient(
                                            colors: [
                                              AppColors.accentEmerald,
                                              AppColors.bubbleSentDark,
                                            ],
                                          )
                                        : null,
                                    color: isMe
                                        ? null
                                        : AppColors.card(context),
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(18),
                                      topRight: const Radius.circular(18),
                                      bottomLeft: Radius.circular(
                                        isMe ? 18 : 6,
                                      ),
                                      bottomRight: Radius.circular(
                                        isMe ? 6 : 18,
                                      ),
                                    ),
                                    border: isMe
                                        ? null
                                        : Border.all(
                                            color: AppColors.cardBorder(
                                              context,
                                            ),
                                          ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x0A0F172A),
                                        blurRadius: 8,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Sender name, Space role badge, and pin indicator above the message content.
                                      if (!isMe || isPinned)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 4,
                                          ),
                                          child: Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              if (!isMe)
                                                Text(
                                                  msg.sender.fullName,
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w800,
                                                    color:
                                                        AppColors.accentEmerald,
                                                  ),
                                                ),
                                              if (!isMe &&
                                                  chat.roleBadgeForUser(
                                                        msg.senderId,
                                                      ) !=
                                                      null)
                                                Builder(
                                                  builder: (_) {
                                                    final badge =
                                                        chat.roleBadgeForUser(
                                                          msg.senderId,
                                                        )!;
                                                    final badgeColor =
                                                        _parseRoleHex(
                                                          badge.color,
                                                        );
                                                    return Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 1.5,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: badgeColor
                                                            .withValues(
                                                              alpha: 0.14,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              10,
                                                            ),
                                                        border: Border.all(
                                                          color: badgeColor
                                                              .withValues(
                                                                alpha: 0.45,
                                                              ),
                                                        ),
                                                      ),
                                                      child: Text(
                                                        badge.name,
                                                        style: TextStyle(
                                                          fontSize: 9.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: badgeColor,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              if (isPinned)
                                                Icon(
                                                  Icons.push_pin_rounded,
                                                  size: 12,
                                                  color: isMe
                                                      ? Colors.amber.shade200
                                                      : AppColors.warning,
                                                ),
                                            ],
                                          ),
                                        ),
                                      // Forwarded label when the message originated in another room.
                                      if (msg.forwardedFromId != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 4,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.forward_rounded,
                                                size: 12,
                                                color: isMe
                                                    ? Colors.white70
                                                    : AppColors.textMuted(
                                                        context,
                                                      ),
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Forwarded',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontStyle: FontStyle.italic,
                                                  color: isMe
                                                      ? Colors.white70
                                                      : AppColors.textMuted(
                                                          context,
                                                        ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      // Quoted reply preview card (from structured `replyTo` or inline `[[reply:...]]` tag).
                                      if (msg.replyTo != null ||
                                          parsed.reply != null)
                                        Container(
                                          margin: const EdgeInsets.only(
                                            bottom: 6,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isMe
                                                ? Colors.white.withValues(
                                                    alpha: 0.14,
                                                  )
                                                : AppColors.inputFill,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border(
                                              left: BorderSide(
                                                width: 3,
                                                color: isMe
                                                    ? Colors.white70
                                                    : AppColors.accentEmerald,
                                              ),
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                msg.replyTo?.senderName ??
                                                    parsed.reply!.senderName,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: isMe
                                                      ? Colors.white
                                                      : AppColors.accentEmerald,
                                                ),
                                              ),
                                              Text(
                                                msg.replyTo != null
                                                    ? (msg.replyTo!.isDeleted
                                                          ? 'This message was deleted'
                                                          : (msg
                                                                    .replyTo!
                                                                    .content
                                                                    .isNotEmpty
                                                                ? msg
                                                                      .replyTo!
                                                                      .content
                                                                : (msg
                                                                          .replyTo!
                                                                          .fileName ??
                                                                      'Attachment')))
                                                    : parsed.reply!.snippet,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: isMe
                                                      ? Colors.white70
                                                      : AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      // Interactive cards for rich message types (GIFs, stickers, locations, contacts, polls, payments, events).
                                      if (const {
                                        'GIF',
                                        'STICKER',
                                        'LOCATION',
                                        'CONTACT',
                                        'POLL',
                                        'PAYMENT_REQUEST',
                                        'EVENT',
                                      }.contains(msg.messageType.toUpperCase()))
                                        RichMessageCardWidget(
                                          chat: chat,
                                          msg: msg,
                                          isMe: isMe,
                                          onOpenDirectPeer: () async {
                                            final targetUserId = msg
                                                .metadata?['userId']
                                                ?.toString();
                                            if (targetUserId != null &&
                                                targetUserId.isNotEmpty) {
                                              final err = await chat
                                                  .startDirectChat(
                                                    '',
                                                    targetUserId: targetUserId,
                                                  );
                                              if (err != null &&
                                                  context.mounted) {
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  SnackBar(content: Text(err)),
                                                );
                                              }
                                            }
                                          },
                                        ),
                                      // File/audio/image attachment widget (GIF and STICKER render via RichMessageCardWidget above).
                                      if (msg.fileUrl != null &&
                                          msg.fileUrl!.trim().isNotEmpty &&
                                          !const {'GIF', 'STICKER'}.contains(
                                            msg.messageType.toUpperCase(),
                                          ))
                                        _buildMessageAttachment(
                                          context,
                                          chat,
                                          msg,
                                          isMe,
                                        ),
                                      // Plain text body (skipped for self-contained rich card message types).
                                      if (parsed.body.trim().isNotEmpty &&
                                          !const {
                                            'GIF',
                                            'STICKER',
                                            'LOCATION',
                                            'CONTACT',
                                            'POLL',
                                          }.contains(
                                            msg.messageType.toUpperCase(),
                                          ))
                                        Text(
                                          parsed.body,
                                          style: TextStyle(
                                            fontSize: 14,
                                            height: 1.38,
                                            color: isMe
                                                ? Colors.white
                                                : AppColors.textMain(context),
                                          ),
                                        ),
                                      const SizedBox(height: 5),
                                      // Footer row: bookmark badge, timestamp, edited label, read ticks, and actions trigger.
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (msg.isSaved) ...[
                                            Icon(
                                              Icons.bookmark_rounded,
                                              size: 12,
                                              color: isMe
                                                  ? Colors.amber.shade200
                                                  : AppColors.accentEmerald,
                                            ),
                                            const SizedBox(width: 4),
                                          ],
                                          Text(
                                            '${msg.createdAt.hour.toString().padLeft(2, '0')}:${msg.createdAt.minute.toString().padLeft(2, '0')}',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color: isMe
                                                  ? Colors.white70
                                                  : AppColors.textMuted(
                                                      context,
                                                    ),
                                            ),
                                          ),
                                          if (msg.isEdited) ...[
                                            const SizedBox(width: 4),
                                            Text(
                                              'edited',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: isMe
                                                    ? Colors.white70
                                                    : AppColors.textMuted(
                                                        context,
                                                      ),
                                              ),
                                            ),
                                          ],
                                          if (isMe) ...[
                                            const SizedBox(width: 4),
                                            Icon(
                                              Icons.done_all_rounded,
                                              size: 14,
                                              color: msg.readByCount > 0
                                                  ? const Color(0xFF6EE7B7)
                                                  : Colors.white70,
                                            ),
                                          ],
                                          const SizedBox(width: 6),
                                          InkWell(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            onTap: () => _openMessageActions(
                                              chat,
                                              msg,
                                              isMe,
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                    vertical: 2,
                                                  ),
                                              child: Icon(
                                                Icons.more_horiz_rounded,
                                                size: 16,
                                                color: isMe
                                                    ? Colors.white70
                                                    : AppColors.textMuted(
                                                        context,
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      // Tappable emoji reaction counters clustered below the bubble footer.
                                      if (msg.reactionsSummary.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: msg.reactionsSummary.map((
                                            r,
                                          ) {
                                            return InkWell(
                                              onTap: () => chat.toggleReaction(
                                                msg.id,
                                                r.emoji,
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: r.reactedByMe
                                                      ? AppColors.accentEmerald
                                                            .withValues(
                                                              alpha: 0.25,
                                                            )
                                                      : (isMe
                                                            ? Colors.white
                                                                  .withValues(
                                                                    alpha: 0.18,
                                                                  )
                                                            : AppColors.pastelPeriwinkle(
                                                                context,
                                                              )),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: r.reactedByMe
                                                      ? Border.all(
                                                          color: AppColors
                                                              .accentEmerald,
                                                        )
                                                      : null,
                                                ),
                                                child: Text(
                                                  '${r.emoji} ${r.count}',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: isMe
                                                        ? Colors.white
                                                        : AppColors.textMain(
                                                            context,
                                                          ),
                                                  ),
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                                  if (isMe)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        left: 8,
                                        bottom: 6,
                                      ),
                                      child: CircleAvatarWidget(
                                        avatarUrl:
                                            msg.sender.avatarUrl ??
                                            chat.circleMe?.avatarUrl,
                                        name:
                                            chat.circleMe?.fullName ??
                                            msg.sender.fullName,
                                        size: 26,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );

                    if (!showDateChip) {
                      return messageWidget;
                    }
                    // Prepend a calendar day chip before the first message of each new day.
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.card(context),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppColors.cardBorder(context),
                              ),
                            ),
                            child: Text(
                              _formatDateLabel(msg.createdAt),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          ),
                        ),
                        messageWidget,
                      ],
                    );
                  },
                ),
          ),
        ),
        // Live typing indicator bar shown above the composer while peers are typing.
        if (typingUsers.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                const SizedBox(
                  width: 8,
                  height: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.accentEmerald,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  typingUsers.length == 1
                      ? '${typingUsers.first.name} is typing…'
                      : '${typingUsers.take(2).map((t) => t.name).join(', ')} are typing…',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accentEmerald,
                  ),
                ),
              ],
            ),
          ),
        _buildComposer(chat),
      ],
    );
  }

  /// Builds the bottom message composer with channel restriction banners, reply/edit preview, emoji/voice trays, and input bar.
  Widget _buildComposer(ChatService chat) {
    final isReadOnly = chat.isChannelReadOnly;
    final slowSec = chat.slowRemainingSeconds;
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.card(context),
          border: Border(top: BorderSide(color: AppColors.cardBorder(context))),
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Show read-only lock warning or slow-mode cooldown notice when posting is restricted.
            if (isReadOnly || slowSec > 0)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isReadOnly
                      ? const Color(0xFFFEF2F2)
                      : AppColors.warning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      isReadOnly ? Icons.lock_rounded : Icons.schedule_rounded,
                      size: 15,
                      color: isReadOnly ? AppColors.error : AppColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isReadOnly
                            ? ((chat.currentChannel?.isLocked ?? false)
                                  ? 'Channel is locked — moderators only.'
                                  : 'Read-only announcement channel for your role.')
                            : 'Slow mode active — wait ${slowSec}s before next message.',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isReadOnly
                              ? AppColors.error
                              : AppColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            // Active reply or edit banner with a dismiss button (clears input if canceling an edit).
            if (_replyingTo != null || _editingMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      _editingMessage != null
                          ? Icons.edit_rounded
                          : Icons.reply_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _editingMessage != null
                            ? 'Editing message'
                            : 'Replying to ${_replyingTo!.sender.fullName}: ${parseReplyPayload(_replyingTo!.content).body}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryDeep,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        final wasEditing = _editingMessage != null;
                        setState(() {
                          _replyingTo = null;
                          _editingMessage = null;
                          _editReplyPrefix = '';
                          if (wasEditing) {
                            _messageController.clear();
                          }
                        });
                      },
                      child: const Icon(Icons.close_rounded, size: 16),
                    ),
                  ],
                ),
              ),
            // Collapsible emoji, GIF, and sticker picker tray.
            if (_showEmojiStrip)
              WhatsAppEmojiPicker(
                showRichTabs: true,
                onClose: () => setState(() => _showEmojiStrip = false),
                onSelected: (emoji) {
                  _messageController.text = '${_messageController.text}$emoji';
                  _messageController.selection = TextSelection.fromPosition(
                    TextPosition(offset: _messageController.text.length),
                  );
                  _onComposerChanged(chat, _messageController.text);
                },
                gifLoader: (query) => chat.searchGifs(query: query),
                stickersLoader: chat.listStickers,
                onGifSelected: (gif) async {
                  await chat.sendMessage(
                    gif.title,
                    replyToId: _replyingTo?.id,
                    fileUrl: gif.url,
                    fileType: 'GIF',
                    fileName: '${gif.title}.gif',
                    messageType: 'GIF',
                    metadata: {
                      'kind': 'GIF',
                      'gifId': gif.id,
                      'title': gif.title,
                      'previewUrl': gif.previewUrl,
                      'url': gif.url,
                    },
                  );
                  if (mounted) {
                    setState(() {
                      _replyingTo = null;
                      _showEmojiStrip = false;
                    });
                  }
                },
                onStickerSelected: (sticker) async {
                  await chat.sendMessage(
                    sticker.label,
                    replyToId: _replyingTo?.id,
                    fileUrl: sticker.imageUrl,
                    fileType: 'STICKER',
                    fileName: sticker.label,
                    messageType: 'STICKER',
                    metadata: {
                      'kind': 'STICKER',
                      'stickerId': sticker.id,
                      'label': sticker.label,
                      'emoji': sticker.emoji,
                      'imageUrl': sticker.imageUrl,
                      'bgColor': sticker.bgColor,
                      'accentColor': sticker.accentColor,
                      'packName': sticker.packName,
                    },
                  );
                  if (mounted) {
                    setState(() {
                      _replyingTo = null;
                      _showEmojiStrip = false;
                    });
                  }
                },
                onOpenCreateSticker: () {
                  setState(() => _showEmojiStrip = false);
                  showCreateStickerDialog(
                    context: context,
                    chat: chat,
                    setUploading: (busy) {
                      if (mounted) {
                        setState(() => _isUploadingAttachment = busy);
                      }
                    },
                    replyToId: _replyingTo?.id,
                    onSentClearReply: () {
                      if (mounted) setState(() => _replyingTo = null);
                    },
                  );
                },
              ),
            // Collapsible inline voice note recorder bar (hidden in read-only rooms).
            if (_showVoiceRecorder && chat.currentChannel != null && !isReadOnly)
              FlutterVoiceRecorderBar(
                chat: chat,
                replyToId: _replyingTo?.id,
                onSentClearReply: () {
                  if (mounted) setState(() => _replyingTo = null);
                },
                onClose: () {
                  if (mounted) setState(() => _showVoiceRecorder = false);
                },
              ),
            // Main composer row: attachment tray, camera, emoji toggle, text field, voice note, and send button.
            Row(
              children: [
                IconButton(
                  tooltip: 'Attach media, location, contact or poll',
                  onPressed:
                      isReadOnly ||
                          _isUploadingAttachment ||
                          chat.currentChannel == null
                      ? null
                      : () => showAttachmentTraySheet(
                          context: context,
                          chat: chat,
                          setUploading: (busy) {
                            if (mounted) {
                              setState(() => _isUploadingAttachment = busy);
                            }
                          },
                          replyToId: _replyingTo?.id,
                          onSentClearReply: () {
                            if (mounted) setState(() => _replyingTo = null);
                          },
                        ),
                  icon: _isUploadingAttachment
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.attach_file_rounded,
                          color: AppColors.textSecondary,
                        ),
                ),
                IconButton(
                  tooltip: 'Camera (Front / Back)',
                  onPressed:
                      isReadOnly ||
                          _isUploadingAttachment ||
                          chat.currentChannel == null
                      ? null
                      : () => showCameraOptionsSheet(
                          context: context,
                          chat: chat,
                          setUploading: (busy) {
                            if (mounted) {
                              setState(() => _isUploadingAttachment = busy);
                            }
                          },
                          replyToId: _replyingTo?.id,
                          onSentClearReply: () {
                            if (mounted) setState(() => _replyingTo = null);
                          },
                        ),
                  icon: const Icon(
                    Icons.photo_camera_outlined,
                    color: AppColors.textSecondary,
                  ),
                ),
                IconButton(
                  tooltip: 'Emoji tray',
                  onPressed: () =>
                      setState(() => _showEmojiStrip = !_showEmojiStrip),
                  icon: Icon(
                    Icons.sentiment_satisfied_alt_rounded,
                    color: _showEmojiStrip
                        ? AppColors.accentEmerald
                        : AppColors.textSecondary,
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    enabled: !isReadOnly,
                    textInputAction: TextInputAction.send,
                    onChanged: (val) => _onComposerChanged(chat, val),
                    onSubmitted: (_) => _handleSubmitMessage(chat),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: AppColors.inputFill,
                      hintText: isReadOnly
                          ? 'Read-only channel'
                          : chat.currentChannel == null
                          ? 'Select a channel or peer first...'
                          : 'Message ${chat.currentChannel!.displayTitle}...',
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: _showVoiceRecorder
                      ? 'Close voice recorder'
                      : 'Record voice note',
                  onPressed: isReadOnly ||
                          _isUploadingAttachment ||
                          chat.currentChannel == null
                      ? null
                      : () => setState(
                          () => _showVoiceRecorder = !_showVoiceRecorder,
                        ),
                  icon: Icon(
                    Icons.mic_rounded,
                    color: _showVoiceRecorder
                        ? AppColors.error
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 4),
                CircleAvatar(
                  backgroundColor: AppColors.accentEmerald,
                  child: IconButton(
                    icon: const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    onPressed: () => _handleSubmitMessage(chat),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Parses a 6-digit `#RRGGBB` hex string into a `Color`, falling back to `AppColors.accentEmerald`.
  Color _parseRoleHex(String hex) {
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      final value = int.tryParse('FF$clean', radix: 16);
      if (value != null) return Color(value);
    }
    return AppColors.accentEmerald;
  }

  /// Maps a channel `type` (`VOICE`, `STAGE`, `FORUM`, `ANNOUNCEMENT`, or `TEXT`) to a Material icon.
  IconData _channelTypeIcon(String type) {
    switch (type.toUpperCase()) {
      case 'VOICE':
        return Icons.volume_up_rounded;
      case 'STAGE':
        return Icons.campaign_rounded;
      case 'FORUM':
        return Icons.forum_outlined;
      case 'ANNOUNCEMENT':
        return Icons.notifications_active_outlined;
      default:
        return Icons.tag_rounded;
    }
  }

  /// Builds the desktop Spaces sidebar with a community switcher strip and channel list.
  Widget _buildDesktopSpacesSidebar(BuildContext context, ChatService chat) {
    final detail = chat.selectedCommunity;
    final activeChannelId = chat.currentChannel?.id;
    return Material(
      color: AppColors.card(context),
      child: SizedBox(
        width: 268,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      detail?.name ?? 'Spaces',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (detail != null && detail.unreadCount > 0)
                    IconButton(
                      tooltip: 'Mark space read',
                      onPressed: () =>
                          unawaited(chat.markCommunityRead(detail.id)),
                      icon: const Icon(
                        Icons.done_all_rounded,
                        size: 18,
                        color: AppColors.accentEmerald,
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _desktopSpaceChatOpen = false),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Hub'),
                  ),
                ],
              ),
            ),
            // Horizontal chip bar for switching between joined Spaces/communities.
            if (chat.communities.isNotEmpty)
              SizedBox(
                height: 36,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  scrollDirection: Axis.horizontal,
                  itemCount: chat.communities.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (ctx, idx) {
                    final comm = chat.communities[idx];
                    final selected = detail?.id == comm.id;
                    return ChoiceChip(
                      label: Text(
                        comm.unreadCount > 0
                            ? '${comm.name} (${comm.unreadCount})'
                            : comm.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: selected,
                      onSelected: (_) =>
                          unawaited(chat.selectCommunity(comm.id)),
                    );
                  },
                ),
              ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            // Channel list for the selected Space, displaying live voice counts and unread badges.
            Expanded(
              child: detail == null
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Select a Space from the strip above.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(10),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                          child: Text(
                            'SPACE CHANNELS (${detail.channels.length})',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        ),
                        ...detail.channels.map((ch) {
                          final selected =
                              _desktopSpaceChatOpen && ch.id == activeChannelId;
                          return ListTile(
                            key: ValueKey('desk-space-ch-${ch.id}'),
                            dense: true,
                            selected: selected,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            leading: Icon(_channelTypeIcon(ch.type), size: 17),
                            title: Text(
                              ch.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: ch.type != 'TEXT'
                                ? Text(
                                    ch.type,
                                    style: const TextStyle(fontSize: 10.5),
                                  )
                                : null,
                            trailing: (ch.activeVoiceCount > 0 ||
                                    (ch.unreadCount > 0 && !selected))
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (ch.activeVoiceCount > 0)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.accentEmerald
                                                .withValues(alpha: 0.16),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '${ch.activeVoiceCount} live',
                                            style: const TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.accentEmerald,
                                            ),
                                          ),
                                        ),
                                      if (ch.unreadCount > 0 && !selected) ...[
                                        if (ch.activeVoiceCount > 0)
                                          const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.accentEmerald,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '${ch.unreadCount}',
                                            style: const TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  )
                                : null,
                            onTap: () {
                              chat.selectChannel(ch);
                              setState(() => _desktopSpaceChatOpen = true);
                            },
                          );
                        }),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pill-shaped selector chip used in the mobile Inbox horizontal section strip.
class _SectionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color? iconColor;
  final bool selected;
  final VoidCallback onTap;

  /// Creates a section chip with `label`, `icon`, selection state, and `onTap` callback.
  const _SectionChip({
    required this.label,
    required this.icon,
    this.iconColor,
    required this.selected,
    required this.onTap,
  });

  /// Renders the pill chip styled according to its `selected` state.
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.pastelHighlightInk(context)
              : AppColors.card(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? AppColors.pastelHighlightInk(context)
                : AppColors.cardBorder(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: selected
                  ? Colors.white
                  : (iconColor ?? AppColors.textMuted(context)),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textMain(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-pane mobile directory listing either campus channels or direct message threads.
class _RoomsDirectory extends StatelessWidget {
  final String title;
  final String emptyText;
  final List<ChatChannelModel> rooms;
  final String? activeId;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback onAction;
  final ValueChanged<ChatChannelModel> onSelect;

  /// Creates a mobile rooms directory view with a creation CTA and room selection handler.
  const _RoomsDirectory({
    required this.title,
    required this.emptyText,
    required this.rooms,
    required this.activeId,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
    required this.onSelect,
  });

  /// Builds the directory header, empty-state placeholder, or list of selectable room tiles.
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            FilledButton.tonalIcon(
              onPressed: onAction,
              icon: Icon(actionIcon, size: 17),
              label: Text(actionLabel),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (rooms.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Text(
              emptyText,
              style: TextStyle(color: AppColors.textMuted(context)),
            ),
          )
        else
          ...rooms.map((room) {
            final isSelected = room.id == activeId;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: isSelected
                    ? AppColors.pastelPeriwinkle(context)
                    : AppColors.card(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: isSelected
                        ? AppColors.pastelHighlightInk(context)
                        : AppColors.cardBorder(context),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap: () => onSelect(room),
                  leading: CircleAvatar(
                    backgroundColor: isSelected
                        ? AppColors.pastelHighlightInk(context)
                        : AppColors.cardBorder(context),
                    child: Icon(
                      room.isDirect ? Icons.person_rounded : Icons.tag_rounded,
                      color: isSelected
                          ? Colors.white
                          : AppColors.textMuted(context),
                      size: 18,
                    ),
                  ),
                  title: Text(
                    room.displayTitle,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    room.description ??
                        (room.isDirect
                            ? ((room.friend?.username != null &&
                                      room.friend!.username!.isNotEmpty)
                                  ? '@${room.friend!.username!} · Direct peer chat'
                                  : 'Direct peer chat')
                            : 'Campus discussion channel'),
                    maxLines: 1,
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
