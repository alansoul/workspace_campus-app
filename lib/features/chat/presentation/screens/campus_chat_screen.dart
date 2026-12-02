import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';
import '../widgets/northstar_circle_panels.dart';

class CampusChatScreen extends ConsumerStatefulWidget {
  const CampusChatScreen({super.key, this.initialChannelId});

  final String? initialChannelId;

  @override
  ConsumerState<CampusChatScreen> createState() => _CampusChatScreenState();
}

class _CampusChatScreenState extends ConsumerState<CampusChatScreen> {
  static const _quickReactions = ['👍', '❤️', '😂', '🔥', '🎉', '👏'];
  static const _composerEmojis = ['😀', '🙌', '🔥', '🚀', '❤️', '👍', '🎉', '💡'];

  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  int _sectionIndex = 0; // 0: Thread, 1: Channels, 2: Directs, 3: Online
  int _mobileNavIndex = 0; // 0: Inbox, 1: Discover, 2: Search, 3: Profile/Privacy
  int _desktopNavIndex = 0; // 0: Messages, 1: Discover, 2: Search, 3: Profile/Privacy
  bool _showSearch = false;
  bool _showPinnedOnly = false;
  bool _showEmojiStrip = false;
  bool _appliedInitialChannel = false;
  ChatMessageModel? _replyingTo;
  ChatMessageModel? _editingMessage;

  @override
  void initState() {
    super.initState();
    final targetId = widget.initialChannelId;
    if (targetId != null && targetId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _trySelectInitialChannel(targetId));
    }
  }

  void _trySelectInitialChannel(String channelId) {
    if (_appliedInitialChannel || !mounted) return;
    final chat = ref.read(chatServiceProvider);
    final match = [...chat.channels, ...chat.directChats]
        .where((c) => c.id == channelId)
        .firstOrNull;
    if (match != null) {
      _appliedInitialChannel = true;
      chat.selectChannel(match);
      setState(() {
        _sectionIndex = 0;
        _mobileNavIndex = 0;
        _desktopNavIndex = 0;
      });
    }
  }

  void _selectChannelById(String channelId) {
    final chat = ref.read(chatServiceProvider);
    final match = [...chat.channels, ...chat.directChats]
        .where((c) => c.id == channelId)
        .firstOrNull;
    if (match != null) {
      chat.selectChannel(match);
      setState(() {
        _sectionIndex = 0;
        _mobileNavIndex = 0;
        _desktopNavIndex = 0;
      });
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleSubmitMessage(ChatService chat) {
    final raw = _messageController.text.trim();
    if (raw.isEmpty) return;

    if (_editingMessage != null) {
      chat.editMessage(_editingMessage!.id, raw);
      setState(() {
        _editingMessage = null;
      });
      _messageController.clear();
      return;
    }

    final payload = _replyingTo != null
        ? formatReplyPayload(
            _replyingTo!.sender.fullName,
            _replyingTo!.content,
            raw,
          )
        : raw;

    chat.sendMessage(payload);
    setState(() {
      _replyingTo = null;
      _showEmojiStrip = false;
    });
    _messageController.clear();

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

  Future<void> _openCreateChannelDialog(ChatService chat) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String? err;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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
                Text(err!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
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

  Future<void> _openAddFriendDialog(ChatService chat) async {
    final emailCtrl = TextEditingController();
    String? err;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Start Direct Message',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Campus email',
                  hintText: 'peer@campus.edu.in',
                ),
              ),
              if (err != null) ...[
                const SizedBox(height: 10),
                Text(err!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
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

  void _openMessageActions(
    ChatService chat,
    ChatMessageModel msg,
    bool isMe,
  ) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final pinned = chat.isPinned(msg.id);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                        child: Text(emoji, style: const TextStyle(fontSize: 20)),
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
                if (!msg.isDeleted)
                  ListTile(
                    leading: Icon(pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded),
                    title: Text(pinned ? 'Unpin from channel' : 'Pin message'),
                    onTap: () {
                      chat.togglePin(msg.id);
                      Navigator.of(ctx).pop();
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
                        const SnackBar(content: Text('Copied message to clipboard')),
                      );
                    },
                  ),
                if (isMe && !msg.isDeleted)
                  ListTile(
                    leading: const Icon(Icons.edit_rounded),
                    title: const Text('Edit message'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      setState(() {
                        _replyingTo = null;
                        _editingMessage = msg;
                        _messageController.text = msg.content;
                      });
                    },
                  ),
                if (isMe && !msg.isDeleted)
                  ListTile(
                    leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                    title: const Text('Delete message', style: TextStyle(color: AppColors.error)),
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

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatServiceProvider);
    final currentUser = ref.watch(authControllerProvider).valueOrNull;
    final activeChannel = chat.currentChannel;
    final targetChannelId = widget.initialChannelId;
    if (targetChannelId != null &&
        targetChannelId.isNotEmpty &&
        !_appliedInitialChannel &&
        (chat.channels.isNotEmpty || chat.directChats.isNotEmpty)) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _trySelectInitialChannel(targetChannelId));
    }

    final query = _searchController.text.trim().toLowerCase();
    final filteredMessages = chat.messages.where((msg) {
      if (_showPinnedOnly && !chat.isPinned(msg.id)) return false;
      if (query.isEmpty) return true;
      return msg.content.toLowerCase().contains(query) ||
          msg.sender.fullName.toLowerCase().contains(query);
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;
        if (isDesktop) {
          return _buildDesktopScaffold(
            context,
            chat,
            activeChannel,
            currentUser?.id,
            filteredMessages,
          );
        }
        return _buildMobileScaffold(
          context,
          chat,
          activeChannel,
          currentUser?.id,
          filteredMessages,
        );
      },
    );
  }

  Widget _buildDesktopScaffold(
    BuildContext context,
    ChatService chat,
    ChatChannelModel? activeChannel,
    String? currentUserId,
    List<ChatMessageModel> filteredMessages,
  ) {
    final presenceStatus = chat.circleMe?.presence.status ?? 'ONLINE';
    final presenceText = chat.circleMe?.presence.customText;

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: _desktopNavIndex,
              onDestinationSelected: (idx) => setState(() => _desktopNavIndex = idx),
              labelType: NavigationRailLabelType.all,
              backgroundColor: AppColors.card(context),
              leading: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 10),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.accentIndigo,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.hub_rounded, color: Colors.white, size: 22),
                ),
              ),
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: CirclePresenceChip(
                      status: presenceStatus,
                      customText: presenceText,
                      onTap: () => setState(() => _desktopNavIndex = 3),
                    ),
                  ),
                ),
              ),
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.chat_bubble_outline_rounded),
                  selectedIcon: Icon(Icons.chat_bubble_rounded),
                  label: Text('Messages'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore_rounded),
                  label: Text('Discover'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.search_rounded),
                  selectedIcon: Icon(Icons.search_rounded),
                  label: Text('Search'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.tune_rounded),
                  selectedIcon: Icon(Icons.tune_rounded),
                  label: Text('Circle Me'),
                ),
              ],
            ),
            VerticalDivider(width: 1, color: AppColors.cardBorder(context)),
            if (_desktopNavIndex == 0) ...[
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
                            icon: const Icon(Icons.add_comment_outlined, size: 20),
                            onPressed: () => _openCreateChannelDialog(chat),
                          ),
                          IconButton(
                            tooltip: 'New direct chat',
                            icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                            onPressed: () => _openAddFriendDialog(chat),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: AppColors.cardBorder(context)),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            child: Text(
                              'Channels (${chat.channels.length})',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          ),
                          ...chat.channels.map((ch) {
                            final selected = ch.id == activeChannel?.id;
                            return ListTile(
                              key: ValueKey('desk-ch-${ch.id}'),
                              dense: true,
                              selected: selected,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              leading: const Icon(Icons.tag_rounded, size: 17),
                              title: Text(
                                ch.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              onTap: () => chat.selectChannel(ch),
                            );
                          }),
                          const SizedBox(height: 14),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            child: Text(
                              'Directs (${chat.directChats.length})',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          ),
                          ...chat.directChats.map((dm) {
                            final selected = dm.id == activeChannel?.id;
                            return ListTile(
                              key: ValueKey('desk-dm-${dm.id}'),
                              dense: true,
                              selected: selected,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              leading: const Icon(Icons.alternate_email_rounded, size: 17),
                              title: Text(
                                dm.displayTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              onTap: () => chat.selectChannel(dm),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                ),
                ),
              ),
              VerticalDivider(width: 1, color: AppColors.cardBorder(context)),
            ],
            Expanded(
              child: _desktopNavIndex == 1
                  ? CircleDiscoverPanel(
                      chat: chat,
                      onOpenedConversation: () => setState(() => _desktopNavIndex = 0),
                    )
                  : _desktopNavIndex == 2
                      ? CircleSearchPanel(
                          chat: chat,
                          onOpenChannelId: _selectChannelById,
                        )
                      : _desktopNavIndex == 3
                          ? CircleProfilePrivacyPanel(chat: chat)
                          : Column(
                              children: [
                                Container(
                                  height: 58,
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  decoration: BoxDecoration(
                                    color: AppColors.card(context),
                                    border: Border(
                                      bottom: BorderSide(color: AppColors.cardBorder(context)),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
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
                                      const Spacer(),
                                      IconButton(
                                        tooltip: 'Search messages',
                                        icon: Icon(
                                          _showSearch ? Icons.close_rounded : Icons.search_rounded,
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
                                          color: _showPinnedOnly ? AppColors.accentIndigo : null,
                                        ),
                                        onPressed: () =>
                                            setState(() => _showPinnedOnly = !_showPinnedOnly),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_showSearch)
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
                                          borderSide:
                                              BorderSide(color: AppColors.cardBorder(context)),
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
            if (_desktopNavIndex == 0) ...[
              VerticalDivider(width: 1, color: AppColors.cardBorder(context)),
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
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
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
                                    backgroundColor: AppColors.primaryContainer,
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
                                  onTap: () => chat.startDirectChat(member.email),
                                );
                              },
                            ),
                    ),
                    const Divider(),
                    Text(
                      '${chat.devices.length} active device(s)',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted(context)),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => _desktopNavIndex = 3),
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

  Widget _buildMobileScaffold(
    BuildContext context,
    ChatService chat,
    ChatChannelModel? activeChannel,
    String? currentUserId,
    List<ChatMessageModel> filteredMessages,
  ) {
    final presenceStatus = chat.circleMe?.presence.status ?? 'ONLINE';
    final presenceText = chat.circleMe?.presence.customText;

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      appBar: AppBar(
        backgroundColor: AppColors.card(context),
        foregroundColor: AppColors.textMain(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 16,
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
                    color: chat.isConnected ? AppColors.success : AppColors.warning,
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
            padding: const EdgeInsets.only(right: 4),
            child: CirclePresenceChip(
              status: presenceStatus,
              customText: presenceText,
              onTap: () => setState(() => _mobileNavIndex = 3),
            ),
          ),
          IconButton(
            tooltip: 'Search messages',
            icon: Icon(_showSearch ? Icons.close_rounded : Icons.search_rounded),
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
              _showPinnedOnly ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              color: _showPinnedOnly ? AppColors.accentIndigo : null,
            ),
            onPressed: () => setState(() => _showPinnedOnly = !_showPinnedOnly),
          ),
          IconButton(
            tooltip: 'New channel',
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: () => _openCreateChannelDialog(chat),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 64,
        selectedIndex: _mobileNavIndex,
        onDestinationSelected: (idx) => setState(() => _mobileNavIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Inbox',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Discover',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_rounded),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Search',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_rounded),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Profile',
          ),
        ],
      ),
      body: _mobileNavIndex == 1
          ? CircleDiscoverPanel(
              chat: chat,
              onOpenedConversation: () => setState(() {
                _mobileNavIndex = 0;
                _sectionIndex = 0;
              }),
            )
          : _mobileNavIndex == 2
              ? CircleSearchPanel(
                  chat: chat,
                  onOpenChannelId: _selectChannelById,
                )
              : _mobileNavIndex == 3
                  ? CircleProfilePrivacyPanel(chat: chat)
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
                                  label: 'Channels (${chat.channels.length})',
                                  icon: Icons.tag_rounded,
                                  selected: _sectionIndex == 1,
                                  onTap: () => setState(() => _sectionIndex = 1),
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
                              ],
                            ),
                          ),
                        ),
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
                                  borderSide: BorderSide(color: AppColors.cardBorder(context)),
                                ),
                              ),
                            ),
                          ),
                        if (chat.errorMessage != null)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFFECACA)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.info_outline, size: 16, color: AppColors.error),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    chat.errorMessage!,
                                    style: const TextStyle(fontSize: 12, color: AppColors.error),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: _buildActiveSection(chat, currentUserId, filteredMessages),
                        ),
                      ],
                    ),
    );
  }

  Widget _buildActiveSection(
    ChatService chat,
    String? currentUserId,
    List<ChatMessageModel> filteredMessages,
  ) {
    if (_sectionIndex == 1) {
      return _RoomsDirectory(
        title: 'Campus Channels',
        emptyText: 'No campus channels yet. Tap + to create your first study group.',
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

    if (_sectionIndex == 2) {
      return _RoomsDirectory(
        title: 'Direct Messages',
        emptyText: 'No peer DMs yet. Add a classmate by institutional email.',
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
                        member.email,
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Message peer',
                  icon: const Icon(Icons.send_rounded, color: AppColors.accentIndigo),
                  onPressed: () {
                    chat.startDirectChat(member.email);
                    setState(() => _sectionIndex = 0);
                  },
                ),
              ],
            ),
          );
        },
      );
    }

    return _buildThreadView(chat, currentUserId, filteredMessages);
  }

  Widget _buildThreadView(
    ChatService chat,
    String? currentUserId,
    List<ChatMessageModel> filteredMessages,
  ) {
    return Column(
      children: [
        Expanded(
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
                              'Long-press any message to reply, react, pin, edit, or delete.',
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
                      itemCount: filteredMessages.length,
                      itemBuilder: (context, idx) {
                        final msg = filteredMessages[idx];
                        final isMe = currentUserId != null && msg.senderId == currentUserId;
                        final parsed = parseReplyPayload(msg.content);
                        final reactionsMap = chat.reactions[msg.id] ?? const {};
                        final isPinned = chat.isPinned(msg.id);

                        return GestureDetector(
                          onLongPress: () => _openMessageActions(chat, msg, isMe),
                          child: Align(
                            alignment:
                                isMe ? Alignment.centerRight : Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width * 0.78,
                              ),
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 5),
                                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                                decoration: BoxDecoration(
                                  gradient: isMe
                                      ? const LinearGradient(
                                          colors: [
                                            Color(0xFF4F46E5),
                                            Color(0xFF6366F1),
                                          ],
                                        )
                                      : null,
                                  color: isMe ? null : AppColors.card(context),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(18),
                                    topRight: const Radius.circular(18),
                                    bottomLeft: Radius.circular(isMe ? 18 : 6),
                                    bottomRight: Radius.circular(isMe ? 6 : 18),
                                  ),
                                  border: isMe
                                      ? null
                                      : Border.all(color: AppColors.cardBorder(context)),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x0A0F172A),
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (!isMe || isPinned)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 4),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (!isMe)
                                              Text(
                                                msg.sender.fullName,
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.accentIndigo,
                                                ),
                                              ),
                                            if (isPinned) ...[
                                              const SizedBox(width: 6),
                                              Icon(
                                                Icons.push_pin_rounded,
                                                size: 12,
                                                color: isMe
                                                    ? Colors.amber.shade200
                                                    : AppColors.warning,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    if (parsed.reply != null && !msg.isDeleted)
                                      Container(
                                        margin: const EdgeInsets.only(bottom: 6),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isMe
                                              ? Colors.white.withValues(alpha: 0.14)
                                              : AppColors.inputFill,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border(
                                            left: BorderSide(
                                              width: 3,
                                              color: isMe
                                                  ? Colors.white70
                                                  : AppColors.accentIndigo,
                                            ),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              parsed.reply!.senderName,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: isMe
                                                    ? Colors.white
                                                    : AppColors.accentIndigo,
                                              ),
                                            ),
                                            Text(
                                              parsed.reply!.snippet,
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
                                    Text(
                                      msg.isDeleted ? 'Message removed' : parsed.body,
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.38,
                                        fontStyle: msg.isDeleted
                                            ? FontStyle.italic
                                            : FontStyle.normal,
                                        color: isMe
                                            ? Colors.white
                                            : AppColors.textMain(context),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '${msg.createdAt.hour.toString().padLeft(2, '0')}:${msg.createdAt.minute.toString().padLeft(2, '0')}',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: isMe
                                                ? Colors.white70
                                                : AppColors.textMuted(context),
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
                                                  : AppColors.textMuted(context),
                                            ),
                                          ),
                                        ],
                                        if (isMe && !msg.isDeleted) ...[
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.done_all_rounded,
                                            size: 14,
                                            color: Colors.white70,
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (reactionsMap.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: reactionsMap.entries.map((entry) {
                                          return InkWell(
                                            onTap: () =>
                                                chat.toggleReaction(msg.id, entry.key),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isMe
                                                    ? Colors.white.withValues(alpha: 0.18)
                                                    : AppColors.pastelPeriwinkle(context),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                '${entry.key} ${entry.value}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: isMe
                                                      ? Colors.white
                                                      : AppColors.textMain(context),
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
                        );
                      },
                    ),
        ),
        _buildComposer(chat),
      ],
    );
  }

  Widget _buildComposer(ChatService chat) {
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
            if (_replyingTo != null || _editingMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                        setState(() {
                          _replyingTo = null;
                          _editingMessage = null;
                        });
                      },
                      child: const Icon(Icons.close_rounded, size: 16),
                    ),
                  ],
                ),
              ),
            if (_showEmojiStrip)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _composerEmojis.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final emoji = _composerEmojis[idx];
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        _messageController.text =
                            '${_messageController.text}$emoji';
                        _messageController.selection = TextSelection.fromPosition(
                          TextPosition(offset: _messageController.text.length),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.inputFill,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(emoji, style: const TextStyle(fontSize: 18)),
                      ),
                    );
                  },
                ),
              ),
            Row(
              children: [
                IconButton(
                  tooltip: 'Emoji tray',
                  onPressed: () =>
                      setState(() => _showEmojiStrip = !_showEmojiStrip),
                  icon: Icon(
                    Icons.sentiment_satisfied_alt_rounded,
                    color: _showEmojiStrip
                        ? AppColors.accentIndigo
                        : AppColors.textSecondary,
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _handleSubmitMessage(chat),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: AppColors.inputFill,
                      hintText: chat.currentChannel == null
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
                const SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor: AppColors.accentIndigo,
                  child: IconButton(
                    icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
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
}

class _SectionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color? iconColor;
  final bool selected;
  final VoidCallback onTap;

  const _SectionChip({
    required this.label,
    required this.icon,
    this.iconColor,
    required this.selected,
    required this.onTap,
  });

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

class _RoomsDirectory extends StatelessWidget {
  final String title;
  final String emptyText;
  final List<ChatChannelModel> rooms;
  final String? activeId;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback onAction;
  final ValueChanged<ChatChannelModel> onSelect;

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
                        (room.isDirect ? room.friend?.email ?? 'Direct peer chat' : 'Campus discussion channel'),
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
