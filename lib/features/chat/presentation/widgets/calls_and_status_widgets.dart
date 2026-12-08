import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';
import 'commerce_event_widgets.dart';

class FlutterCallsHistoryAndLinksSection extends StatefulWidget {
  final ChatService chat;

  const FlutterCallsHistoryAndLinksSection({super.key, required this.chat});

  @override
  State<FlutterCallsHistoryAndLinksSection> createState() =>
      _FlutterCallsHistoryAndLinksSectionState();
}

class _FlutterCallsHistoryAndLinksSectionState
    extends State<FlutterCallsHistoryAndLinksSection> {
  String _filter = 'all';
  bool _loading = false;
  List<CallHistoryItemModel> _history = const [];
  List<CallLinkModel> _links = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final results = await Future.wait([
      widget.chat.listCallHistory(filter: _filter),
      widget.chat.listCallLinks(),
    ]);
    if (!mounted) return;
    setState(() {
      _history = results[0] as List<CallHistoryItemModel>;
      _links = results[1] as List<CallLinkModel>;
      _loading = false;
    });
  }

  Future<void> _openCreateCallLinkDialog() async {
    final titleCtrl = TextEditingController();
    bool isVideo = true;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Create Shareable Call Link',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Call title',
                  hintText: 'e.g. Sprint Standup',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Video enabled', style: TextStyle(fontSize: 13)),
                value: isVideo,
                onChanged: (v) => setDialogState(() => isVideo = v),
              ),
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
                      if (titleCtrl.text.trim().isEmpty) return;
                      setDialogState(() => saving = true);
                      final created = await widget.chat.createCallLink(
                        title: titleCtrl.text.trim(),
                        isVideo: isVideo,
                      );
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      if (created != null) {
                        unawaited(_load());
                      }
                    },
              child: const Text('Create Link'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
  }

  String _fmtDuration(int sec) {
    if (sec <= 0) return '0:00';
    final m = sec ~/ 60;
    final s = sec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Call Links & Scheduled Calls',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: _openCreateCallLinkDialog,
              icon: const Icon(Icons.link_rounded, size: 16),
              label: const Text('Create Link'),
            ),
          ],
        ),
        if (_links.isNotEmpty) ...[
          const SizedBox(height: 8),
          ..._links.map(
            (lk) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: AppColors.card(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: AppColors.cardBorder(context)),
                ),
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    lk.isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                    color: AppColors.accentEmerald,
                  ),
                  title: Text(
                    '${lk.title} (${lk.code})',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  subtitle: Text(
                    lk.scheduledFor != null
                        ? 'Scheduled · ${lk.scheduledFor!.toLocal()}'
                        : 'Instant call link',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Copy call code',
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: lk.code));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Copied call code ${lk.code}')),
                          );
                        },
                      ),
                      IconButton(
                        tooltip: 'Revoke link',
                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                        onPressed: () async {
                          await widget.chat.revokeCallLink(lk.id);
                          unawaited(_load());
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        const Text(
          'Call History',
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: const [
            ('all', 'All'),
            ('missed', 'Missed'),
            ('incoming', 'Incoming'),
            ('outgoing', 'Outgoing'),
          ].map((entry) {
            final selected = _filter == entry.$1;
            return ChoiceChip(
              label: Text(entry.$2),
              selected: selected,
              onSelected: (_) {
                setState(() => _filter = entry.$1);
                unawaited(_load());
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (_history.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'No $_filter calls recorded yet.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted(context)),
            ),
          )
        else
          ..._history.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: AppColors.card(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: AppColors.cardBorder(context)),
                ),
                child: ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 17,
                    backgroundColor: item.missed
                        ? AppColors.error.withValues(alpha: 0.14)
                        : AppColors.accentEmerald.withValues(alpha: 0.14),
                    child: Icon(
                      item.missed
                          ? Icons.call_missed_rounded
                          : item.direction == 'INCOMING'
                          ? Icons.call_received_rounded
                          : Icons.call_made_rounded,
                      size: 16,
                      color: item.missed ? AppColors.error : AppColors.accentEmerald,
                    ),
                  ),
                  title: Text(
                    item.title,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  subtitle: Text(
                    '${item.missed ? 'Missed' : item.direction} · ${item.isVideo ? 'Video' : 'Voice'}${item.durationSec > 0 ? ' · ${_fmtDuration(item.durationSec)}' : ''}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class FlutterAvatarDpCard extends StatefulWidget {
  final ChatService chat;

  const FlutterAvatarDpCard({super.key, required this.chat});

  @override
  State<FlutterAvatarDpCard> createState() => _FlutterAvatarDpCardState();
}

class _FlutterAvatarDpCardState extends State<FlutterAvatarDpCard> {
  bool _uploading = false;

  Future<void> _pickAndUploadDp() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 256,
      maxHeight: 256,
      imageQuality: 78,
    );
    if (picked == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      final base64Uri = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      if (base64Uri.length <= 135000) {
        await widget.chat.updateCircleProfile(avatarUrl: base64Uri);
      } else {
        final uploaded = await widget.chat.uploadAttachmentBytes(
          bytes: bytes,
          fileName: picked.name.isNotEmpty ? picked.name : 'avatar.jpg',
        );
        final url = uploaded?['fileUrl']?.toString();
        if (url != null) {
          await widget.chat.updateCircleProfile(avatarUrl: url);
        }
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.chat.circleMe;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Row(
        children: [
          CircleAvatarWidget(
            avatarUrl: me?.avatarUrl,
            name: me?.fullName ?? 'Me',
            size: 52,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Display Picture (DP)',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  'Shown on DMs, Spaces & 24h Status updates',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted(context)),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _uploading ? null : _pickAndUploadDp,
                      icon: _uploading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.photo_camera_outlined, size: 15),
                      label: const Text('Change DP'),
                    ),
                    if (me?.avatarUrl != null && me!.avatarUrl!.isNotEmpty)
                      TextButton(
                        onPressed: _uploading
                            ? null
                            : () => widget.chat.updateCircleProfile(avatarUrl: ''),
                        child: const Text('Remove'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FlutterStatusUpdatesSection extends StatefulWidget {
  final ChatService chat;
  final CircleStatusFeedModel? initialFeed;

  const FlutterStatusUpdatesSection({
    super.key,
    required this.chat,
    this.initialFeed,
  });

  @override
  State<FlutterStatusUpdatesSection> createState() =>
      _FlutterStatusUpdatesSectionState();
}

class _FlutterStatusUpdatesSectionState extends State<FlutterStatusUpdatesSection> {
  CircleStatusFeedModel _feed = const CircleStatusFeedModel();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialFeed != null) {
      _feed = widget.initialFeed!;
    } else {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final data = await widget.chat.getStatusFeed();
    if (!mounted) return;
    setState(() {
      _feed = data;
      _loading = false;
    });
  }

  Future<void> _openCreateStatusDialog() async {
    final textCtrl = TextEditingController();
    String bgColor = '#008069';
    String privacy = 'EVERYONE';
    bool posting = false;
    const swatches = ['#008069', '#1D4ED8', '#7C3AED', '#BE123C', '#D97706'];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'New 24h Status Update',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: textCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Share a quick campus update or photo caption…',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: swatches.map((hex) {
                    final color = Color(int.parse('FF${hex.substring(1)}', radix: 16));
                    return InkWell(
                      onTap: () => setDialogState(() => bgColor = hex),
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: color,
                        child: bgColor == hex
                            ? const Icon(Icons.check, size: 15, color: Colors.white)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: privacy,
                  decoration: const InputDecoration(labelText: 'Privacy', isDense: true),
                  items: const [
                    DropdownMenuItem(value: 'EVERYONE', child: Text('Campus Everyone')),
                    DropdownMenuItem(value: 'CONTACTS', child: Text('Contacts Only')),
                    DropdownMenuItem(value: 'ONLY_ME', child: Text('Only Me')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => privacy = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: posting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_library_outlined, size: 16),
              label: const Text('Photo'),
              onPressed: posting
                  ? null
                  : () async {
                      final picked = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 84,
                      );
                      if (picked == null) return;
                      setDialogState(() => posting = true);
                      final bytes = await picked.readAsBytes();
                      final uploaded = await widget.chat.uploadAttachmentBytes(
                        bytes: bytes,
                        fileName: picked.name.isNotEmpty ? picked.name : 'status.jpg',
                      );
                      final mediaUrl = uploaded?['fileUrl']?.toString();
                      if (mediaUrl != null) {
                        await widget.chat.createStatus(
                          mediaType: 'IMAGE',
                          mediaUrl: mediaUrl,
                          textContent: textCtrl.text.trim().isNotEmpty
                              ? textCtrl.text.trim()
                              : null,
                          bgColor: bgColor,
                          privacy: privacy,
                        );
                      }
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      unawaited(_load());
                    },
            ),
            FilledButton(
              onPressed: posting
                  ? null
                  : () async {
                      if (textCtrl.text.trim().isEmpty) return;
                      setDialogState(() => posting = true);
                      await widget.chat.createStatus(
                        mediaType: 'TEXT',
                        textContent: textCtrl.text.trim(),
                        bgColor: bgColor,
                        privacy: privacy,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      unawaited(_load());
                    },
              child: const Text('Publish'),
            ),
          ],
        ),
      ),
    );
    textCtrl.dispose();
  }

  Future<void> _openEditStatusDialog(CircleStatusItemModel item) async {
    final textCtrl = TextEditingController(text: item.textContent ?? '');
    String bgColor = item.bgColor.isNotEmpty ? item.bgColor : '#008069';
    String privacy = item.privacy.isNotEmpty ? item.privacy : 'EVERYONE';
    bool saving = false;
    const swatches = ['#008069', '#1D4ED8', '#7C3AED', '#BE123C', '#D97706'];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Edit 24h Status',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: textCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Update status text or caption…',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: swatches.map((hex) {
                    final color = Color(int.parse('FF${hex.substring(1)}', radix: 16));
                    return InkWell(
                      onTap: () => setDialogState(() => bgColor = hex),
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: color,
                        child: bgColor == hex
                            ? const Icon(Icons.check, size: 15, color: Colors.white)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: const ['EVERYONE', 'CONTACTS', 'ONLY_ME'].contains(privacy)
                      ? privacy
                      : 'EVERYONE',
                  decoration: const InputDecoration(labelText: 'Privacy', isDense: true),
                  items: const [
                    DropdownMenuItem(value: 'EVERYONE', child: Text('Campus Everyone')),
                    DropdownMenuItem(value: 'CONTACTS', child: Text('Contacts Only')),
                    DropdownMenuItem(value: 'ONLY_ME', child: Text('Only Me')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => privacy = v);
                  },
                ),
              ],
            ),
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
                      if (item.mediaType == 'TEXT' && textCtrl.text.trim().isEmpty) {
                        return;
                      }
                      setDialogState(() => saving = true);
                      await widget.chat.updateStatus(
                        item.id,
                        textContent: textCtrl.text.trim(),
                        bgColor: bgColor,
                        privacy: privacy,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      unawaited(_load());
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    textCtrl.dispose();
  }

  void _openStoryViewer(
    String title,
    List<CircleStatusItemModel> items, {
    required bool isMine,
    int initialIndex = 0,
  }) {
    if (items.isEmpty) return;
    int idx = initialIndex.clamp(0, items.length - 1);
    if (!isMine) {
      unawaited(widget.chat.markStatusViewed(items[idx].id).then((_) => _load()));
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setViewerState) {
          final current = items[idx];
          final mediaResolved = widget.chat.resolveMediaUrlWithToken(current.mediaUrl);
          return AlertDialog(
            backgroundColor: Color(
              int.tryParse('FF${current.bgColor.replaceFirst('#', '')}', radix: 16) ??
                  0xFF008069,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (items.length > 1) ...[
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: Container(
                            height: 3,
                            margin: EdgeInsets.only(right: i < items.length - 1 ? 4 : 0),
                            decoration: BoxDecoration(
                              color: i <= idx ? Colors.white : Colors.white30,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${idx + 1}/${items.length}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mediaResolved != null &&
                      mediaResolved.isNotEmpty &&
                      current.mediaType == 'IMAGE') ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(
                        mediaResolved,
                        headers: widget.chat.mediaAuthHeaders.isEmpty
                            ? null
                            : widget.chat.mediaAuthHeaders,
                        height: 220,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white70,
                          size: 48,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if ((current.textContent ?? '').isNotEmpty)
                    Text(
                      current.textContent!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else if (mediaResolved == null || mediaResolved.isEmpty)
                    const Text(
                      'Media status update',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  if (isMine) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Viewed by ${current.viewCount} peer(s)',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              if (idx > 0)
                TextButton(
                  onPressed: () => setViewerState(() => idx -= 1),
                  child: const Text('Prev', style: TextStyle(color: Colors.white)),
                ),
              if (idx < items.length - 1)
                TextButton(
                  onPressed: () {
                    setViewerState(() => idx += 1);
                    if (!isMine) {
                      unawaited(
                        widget.chat.markStatusViewed(items[idx].id).then((_) => _load()),
                      );
                    }
                  },
                  child: const Text('Next', style: TextStyle(color: Colors.white)),
                ),
              if (isMine) ...[
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    unawaited(_openEditStatusDialog(current));
                  },
                  child: const Text('Edit', style: TextStyle(color: Colors.white)),
                ),
                TextButton(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    await widget.chat.deleteStatus(current.id);
                    unawaited(_load());
                  },
                  child: const Text('Remove', style: TextStyle(color: Colors.white70)),
                ),
              ],
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Close', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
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
          Row(
            children: [
              const Expanded(
                child: Text(
                  '24h Status Updates',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _openCreateStatusDialog,
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Add Status'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Center(child: CircularProgressIndicator(strokeWidth: 2))
          else ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: CircleAvatar(
                backgroundColor: AppColors.accentEmerald,
                child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
              ),
              title: const Text('My Status', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                _feed.myStatuses.isNotEmpty
                    ? '${_feed.myStatuses.length} active · ${_feed.myStatuses.first.viewCount} views'
                    : 'Tap Add Status to share a 24h update',
                style: const TextStyle(fontSize: 11.5),
              ),
              onTap: _feed.myStatuses.isNotEmpty
                  ? () => _openStoryViewer('My Status', _feed.myStatuses, isMine: true)
                  : _openCreateStatusDialog,
            ),
            if (_feed.myStatuses.isNotEmpty) ...[
              const SizedBox(height: 6),
              ..._feed.myStatuses.asMap().entries.map((entry) {
                final stIdx = entry.key;
                final st = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _openStoryViewer(
                            'My Status',
                            _feed.myStatuses,
                            isMine: true,
                            initialIndex: stIdx,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppColors.inputFill,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 6,
                                  backgroundColor: Color(
                                    int.tryParse('FF${st.bgColor.replaceFirst('#', '')}', radix: 16) ??
                                        0xFF008069,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    st.textContent?.isNotEmpty == true
                                        ? st.textContent!
                                        : '${st.mediaType} update',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Text(
                                  '${st.viewCount} views',
                                  style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(context)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit status',
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        onPressed: () => _openEditStatusDialog(st),
                      ),
                      IconButton(
                        tooltip: 'Remove status',
                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                        onPressed: () async {
                          await widget.chat.deleteStatus(st.id);
                          unawaited(_load());
                        },
                      ),
                    ],
                  ),
                );
              }),
            ],
            if (_feed.recent.isNotEmpty) ...[
              const Divider(),
              Text(
                'Recent Updates (${_feed.recent.length})',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.accentEmerald,
                ),
              ),
              ..._feed.recent.map(
                (grp) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(grp.authorName, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${grp.unviewedCount} new update(s)', style: const TextStyle(fontSize: 11)),
                  onTap: () => _openStoryViewer(grp.authorName, grp.items, isMine: false),
                ),
              ),
            ],
            if (_feed.viewed.isNotEmpty) ...[
              const Divider(),
              Text(
                'Viewed (${_feed.viewed.length})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted(context),
                ),
              ),
            ],
          ],
        ],
          ),
        ),
      ),
    );
  }
}
