import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';
import 'commerce_event_widgets.dart';

Future<void> showAttachmentTraySheet({
  required BuildContext context,
  required ChatService chat,
  required ValueChanged<bool> setUploading,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.card(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Share to Northstar Circle',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 10,
              childAspectRatio: 0.92,
              children: [
                _TrayOption(
                  icon: Icons.photo_library_rounded,
                  label: 'Gallery',
                  color: const Color(0xFF6366F1),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await _pickAndUploadGallery(
                      context: context,
                      chat: chat,
                      setUploading: setUploading,
                      replyToId: replyToId,
                      onSentClearReply: onSentClearReply,
                    );
                  },
                ),
                _TrayOption(
                  icon: Icons.camera_alt_rounded,
                  label: 'Camera',
                  color: const Color(0xFFE11D48),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await showCameraOptionsSheet(
                      context: context,
                      chat: chat,
                      setUploading: setUploading,
                      replyToId: replyToId,
                      onSentClearReply: onSentClearReply,
                    );
                  },
                ),
                _TrayOption(
                  icon: Icons.description_rounded,
                  label: 'Document',
                  color: const Color(0xFF7C3AED),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await _showDocumentSheet(
                      context: context,
                      chat: chat,
                      replyToId: replyToId,
                      onSentClearReply: onSentClearReply,
                    );
                  },
                ),
                _TrayOption(
                  icon: Icons.location_on_rounded,
                  label: 'Location',
                  color: const Color(0xFF059669),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await _showLocationSheet(
                      context: context,
                      chat: chat,
                      replyToId: replyToId,
                      onSentClearReply: onSentClearReply,
                    );
                  },
                ),
                _TrayOption(
                  icon: Icons.person_rounded,
                  label: 'Contact',
                  color: const Color(0xFF0284C7),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await _showContactSheet(
                      context: context,
                      chat: chat,
                      replyToId: replyToId,
                      onSentClearReply: onSentClearReply,
                    );
                  },
                ),
                _TrayOption(
                  icon: Icons.poll_rounded,
                  label: 'Poll',
                  color: const Color(0xFFD97706),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await _showPollSheet(context: context, chat: chat);
                  },
                ),
                _TrayOption(
                  icon: Icons.currency_rupee_rounded,
                  label: 'Payment',
                  color: const Color(0xFF008069),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await showPaymentRequestDialog(
                      context: context,
                      chat: chat,
                    );
                  },
                ),
                _TrayOption(
                  icon: Icons.event_rounded,
                  label: 'Event',
                  color: const Color(0xFF4F46E5),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await showCreateEventDialog(
                      context: context,
                      chat: chat,
                    );
                  },
                ),
                _TrayOption(
                  icon: Icons.sticky_note_2_rounded,
                  label: 'Sticker',
                  color: AppColors.accentEmerald,
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await showCreateStickerDialog(
                      context: context,
                      chat: chat,
                      setUploading: setUploading,
                      replyToId: replyToId,
                      onSentClearReply: onSentClearReply,
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _TrayOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _TrayOption({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

Future<void> _pickAndUploadGallery({
  required BuildContext context,
  required ChatService chat,
  required ValueChanged<bool> setUploading,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  final kind = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Choose media type',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop('image'),
          child: const Text('Photo'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop('video'),
          child: const Text('Video'),
        ),
      ],
    ),
  );
  if (kind == null || !context.mounted) return;
  try {
    final picker = ImagePicker();
    final XFile? picked = kind == 'video'
        ? await picker.pickVideo(source: ImageSource.gallery)
        : await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!context.mounted) return;
    setUploading(true);
    final err = await chat.uploadAndSendAttachment(
      bytes: bytes,
      fileName: picked.name.isNotEmpty
          ? picked.name
          : (kind == 'video' ? 'video.mp4' : 'photo.jpg'),
      replyToId: replyToId,
      messageTypeOverride: kind == 'video' ? 'VIDEO' : 'IMAGE',
    );
    if (!context.mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      onSentClearReply?.call();
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not pick media: $e')));
    }
  } finally {
    if (context.mounted) setUploading(false);
  }
}

Future<void> showCameraOptionsSheet({
  required BuildContext context,
  required ChatService chat,
  required ValueChanged<bool> setUploading,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  CameraDevice device = CameraDevice.rear;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.card(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Camera (Front / Back)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              SegmentedButton<CameraDevice>(
                segments: const [
                  ButtonSegment(
                    value: CameraDevice.rear,
                    label: Text('Back Camera'),
                    icon: Icon(Icons.camera_rear_rounded),
                  ),
                  ButtonSegment(
                    value: CameraDevice.front,
                    label: Text('Front Camera'),
                    icon: Icon(Icons.camera_front_rounded),
                  ),
                ],
                selected: {device},
                onSelectionChanged: (s) =>
                    setModalState(() => device = s.first),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.photo_camera_rounded),
                      label: const Text('Take Photo'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await _captureFromCamera(
                          context: context,
                          chat: chat,
                          setUploading: setUploading,
                          isVideo: false,
                          device: device,
                          replyToId: replyToId,
                          onSentClearReply: onSentClearReply,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.videocam_rounded),
                      label: const Text('Record Video'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await _captureFromCamera(
                          context: context,
                          chat: chat,
                          setUploading: setUploading,
                          isVideo: true,
                          device: device,
                          replyToId: replyToId,
                          onSentClearReply: onSentClearReply,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> _captureFromCamera({
  required BuildContext context,
  required ChatService chat,
  required ValueChanged<bool> setUploading,
  required bool isVideo,
  required CameraDevice device,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  try {
    final picker = ImagePicker();
    final XFile? captured = isVideo
        ? await picker.pickVideo(
            source: ImageSource.camera,
            preferredCameraDevice: device,
            maxDuration: const Duration(minutes: 2),
          )
        : await picker.pickImage(
            source: ImageSource.camera,
            preferredCameraDevice: device,
            imageQuality: 85,
          );
    if (captured == null) return;
    final bytes = await captured.readAsBytes();
    if (!context.mounted) return;
    setUploading(true);
    final err = await chat.uploadAndSendAttachment(
      bytes: bytes,
      fileName: captured.name.isNotEmpty
          ? captured.name
          : (isVideo ? 'camera-video.mp4' : 'camera-photo.jpg'),
      caption: isVideo ? 'Camera video' : 'Camera photo',
      replyToId: replyToId,
      messageTypeOverride: isVideo ? 'VIDEO' : 'IMAGE',
    );
    if (!context.mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      onSentClearReply?.call();
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Camera unavailable: $e')));
    }
  } finally {
    if (context.mounted) setUploading(false);
  }
}

Future<void> _showDocumentSheet({
  required BuildContext context,
  required ChatService chat,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  final titleCtrl = TextEditingController();
  final linkCtrl = TextEditingController();
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Share Document Link',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: titleCtrl,
            decoration: const InputDecoration(
              labelText: 'Document name',
              hintText: 'e.g. Lab-Report-Week6.pdf',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: linkCtrl,
            decoration: const InputDecoration(
              labelText: 'Document URL (Drive / PDF)',
              hintText: 'https://...',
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
            final name = titleCtrl.text.trim();
            final url = linkCtrl.text.trim();
            if (name.isEmpty) return;
            await chat.sendMessage(
              url.isNotEmpty ? '$name\n$url' : name,
              replyToId: replyToId,
              fileUrl: url.isNotEmpty ? url : null,
              fileType: 'DOCUMENT',
              fileName: name,
              messageType: 'FILE',
            );
            onSentClearReply?.call();
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          child: const Text('Send'),
        ),
      ],
    ),
  );
  titleCtrl.dispose();
  linkCtrl.dispose();
}

Future<void> _showLocationSheet({
  required BuildContext context,
  required ChatService chat,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  const presets = [
    (
      label: 'Academic Block A',
      address: 'Northstar Campus Core',
      lat: 21.1285,
      lng: 81.7662,
    ),
    (
      label: 'Central Library & Study Hall',
      address: '2nd Floor Quiet Wing',
      lat: 21.1292,
      lng: 81.7654,
    ),
    (
      label: 'SAC Auditorium',
      address: 'Student Activity Center',
      lat: 21.1278,
      lng: 81.7670,
    ),
    (
      label: 'Campus Cafeteria',
      address: 'Main Food Court',
      lat: 21.1271,
      lng: 81.7659,
    ),
  ];
  final customLabelCtrl = TextEditingController();

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.card(context),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        14,
        18,
        MediaQuery.of(ctx).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Share Location',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: customLabelCtrl,
            decoration: InputDecoration(
              hintText: 'Custom spot label (optional)...',
              isDense: true,
              suffixIcon: IconButton(
                icon: const Icon(Icons.send_rounded),
                onPressed: () async {
                  final label = customLabelCtrl.text.trim();
                  if (label.isEmpty) return;
                  await chat.sendMessage(
                    label,
                    replyToId: replyToId,
                    messageType: 'LOCATION',
                    metadata: {
                      'kind': 'LOCATION',
                      'label': label,
                      'address': 'Shared campus pin',
                      'lat': 21.1285,
                      'lng': 81.7662,
                    },
                  );
                  onSentClearReply?.call();
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Quick Campus Landmarks',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          ...presets.map(
            (loc) => ListTile(
              dense: true,
              leading: const CircleAvatar(
                backgroundColor: Color(0xFF059669),
                child: Icon(
                  Icons.location_on_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              title: Text(
                loc.label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                loc.address,
                style: const TextStyle(fontSize: 11.5),
              ),
              onTap: () async {
                await chat.sendMessage(
                  loc.label,
                  replyToId: replyToId,
                  messageType: 'LOCATION',
                  metadata: {
                    'kind': 'LOCATION',
                    'label': loc.label,
                    'address': loc.address,
                    'lat': loc.lat,
                    'lng': loc.lng,
                  },
                );
                onSentClearReply?.call();
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ),
        ],
      ),
    ),
  );
  customLabelCtrl.dispose();
}

Future<void> _showContactSheet({
  required BuildContext context,
  required ChatService chat,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  await chat.searchUsers('');
  if (!context.mounted) return;
  final searchCtrl = TextEditingController();

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.card(context),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => SizedBox(
        height: 420,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Share Peer Contact',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: searchCtrl,
                onChanged: (v) async {
                  await chat.searchUsers(v);
                  if (ctx.mounted) setModalState(() {});
                },
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search campus peers by name or @username...',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: chat.directoryUsers.isEmpty
                    ? Center(
                        child: Text(
                          'No matching peers found.',
                          style: TextStyle(color: AppColors.textMuted(context)),
                        ),
                      )
                    : ListView.builder(
                        itemCount: chat.directoryUsers.length,
                        itemBuilder: (_, idx) {
                          final u = chat.directoryUsers[idx];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppColors.accentEmerald,
                              child: Text(
                                u.fullName.isNotEmpty
                                    ? u.fullName[0].toUpperCase()
                                    : 'P',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            title: Text(
                              u.fullName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text('@${u.username}'),
                            trailing: const Icon(Icons.send_rounded, size: 18),
                            onTap: () async {
                              await chat.sendMessage(
                                u.fullName,
                                replyToId: replyToId,
                                messageType: 'CONTACT',
                                metadata: {
                                  'kind': 'CONTACT',
                                  'userId': u.id,
                                  'fullName': u.fullName,
                                  'username': u.username,
                                },
                              );
                              onSentClearReply?.call();
                              if (ctx.mounted) Navigator.of(ctx).pop();
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  searchCtrl.dispose();
}

Future<void> _showPollSheet({
  required BuildContext context,
  required ChatService chat,
}) async {
  final channel = chat.currentChannel;
  if (channel == null) return;
  final questionCtrl = TextEditingController();
  final optionCtrls = [TextEditingController(), TextEditingController()];
  bool allowMultiple = false;
  bool submitting = false;

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.card(context),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          14,
          18,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Create Poll',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: questionCtrl,
                decoration: const InputDecoration(
                  labelText: 'Question',
                  hintText: 'e.g. Best time for sprint demo?',
                ),
              ),
              const SizedBox(height: 10),
              ...List.generate(optionCtrls.length, (i) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: optionCtrls[i],
                          decoration: InputDecoration(
                            labelText: 'Option ${i + 1}',
                            isDense: true,
                          ),
                        ),
                      ),
                      if (optionCtrls.length > 2)
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                          onPressed: () {
                            setModalState(() {
                              optionCtrls.removeAt(i).dispose();
                            });
                          },
                        ),
                    ],
                  ),
                );
              }),
              if (optionCtrls.length < 6)
                TextButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add option'),
                  onPressed: () {
                    setModalState(() {
                      optionCtrls.add(TextEditingController());
                    });
                  },
                ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Allow multiple answers',
                  style: TextStyle(fontSize: 13),
                ),
                value: allowMultiple,
                onChanged: (v) => setModalState(() => allowMultiple = v),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          final q = questionCtrl.text.trim();
                          final opts = optionCtrls
                              .map((c) => c.text.trim())
                              .where((s) => s.isNotEmpty)
                              .toList();
                          if (q.isEmpty || opts.length < 2) return;
                          setModalState(() => submitting = true);
                          final err = await chat.createPoll(
                            channelId: channel.id,
                            question: q,
                            options: opts,
                            allowMultiple: allowMultiple,
                          );
                          if (!ctx.mounted) return;
                          if (err != null) {
                            setModalState(() => submitting = false);
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text(err)));
                          } else {
                            Navigator.of(ctx).pop();
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Post Poll'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  questionCtrl.dispose();
  for (final c in optionCtrls) {
    c.dispose();
  }
}

Future<void> showCreateStickerDialog({
  required BuildContext context,
  required ChatService chat,
  required ValueChanged<bool> setUploading,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  final labelCtrl = TextEditingController();
  XFile? chosen;
  bool saving = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Create Custom Sticker',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(chosen == null ? 'Pick sticker image' : chosen!.name),
              onPressed: () async {
                final picked = await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 85,
                );
                if (picked != null) {
                  setDialogState(() => chosen = picked);
                }
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: labelCtrl,
              decoration: const InputDecoration(
                labelText: 'Sticker caption / name',
                hintText: 'e.g. Ship It!',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: saving || chosen == null
                ? null
                : () async {
                    setDialogState(() => saving = true);
                    try {
                      final bytes = await chosen!.readAsBytes();
                      setUploading(true);
                      final uploaded = await chat.uploadAttachmentBytes(
                        bytes: bytes,
                        fileName: chosen!.name.isNotEmpty
                            ? chosen!.name
                            : 'sticker.png',
                      );
                      final url = uploaded?['fileUrl']?.toString();
                      if (url == null) return;
                      final label = labelCtrl.text.trim().isNotEmpty
                          ? labelCtrl.text.trim()
                          : 'Custom Sticker';
                      final created = await chat.createSticker(
                        label: label,
                        imageUrl: url,
                      );
                      await chat.sendMessage(
                        label,
                        replyToId: replyToId,
                        fileUrl: created?.imageUrl ?? url,
                        fileType: 'STICKER',
                        fileName: label,
                        messageType: 'STICKER',
                        metadata: {
                          'kind': 'STICKER',
                          'stickerId': created?.id ?? 'custom',
                          'label': label,
                          'imageUrl': created?.imageUrl ?? url,
                          'packName': 'My Stickers',
                        },
                      );
                      onSentClearReply?.call();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } finally {
                      if (context.mounted) setUploading(false);
                      if (ctx.mounted) setDialogState(() => saving = false);
                    }
                  },
            child: saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save & Send'),
          ),
        ],
      ),
    ),
  );
  labelCtrl.dispose();
}

class RichMessageCardWidget extends StatelessWidget {
  final ChatService chat;
  final ChatMessageModel msg;
  final bool isMe;
  final VoidCallback? onOpenDirectPeer;

  const RichMessageCardWidget({
    super.key,
    required this.chat,
    required this.msg,
    required this.isMe,
    this.onOpenDirectPeer,
  });

  bool get handlesBodySuppression => const {
    'GIF',
    'STICKER',
    'LOCATION',
    'CONTACT',
    'POLL',
    'PAYMENT_REQUEST',
    'EVENT',
  }.contains(msg.messageType.toUpperCase());

  @override
  Widget build(BuildContext context) {
    final type = msg.messageType.toUpperCase();
    final meta = msg.metadata ?? const <String, dynamic>{};

    if (type == 'PAYMENT_REQUEST' && msg.paymentRequest != null) {
      return FlutterPaymentRequestCard(
        chat: chat,
        payment: msg.paymentRequest!,
        isMe: isMe,
      );
    }
    if (type == 'EVENT' && msg.eventCard != null) {
      return FlutterEventCardWidget(
        chat: chat,
        event: msg.eventCard!,
      );
    }
    if (type == 'POLL' && msg.poll != null) {
      return _buildPollCard(context, msg.poll!);
    }
    if (type == 'LOCATION') {
      return _buildLocationCard(context, meta);
    }
    if (type == 'CONTACT') {
      return _buildContactCard(context, meta);
    }
    if (type == 'STICKER' || msg.fileType == 'STICKER') {
      return _buildStickerCard(context, meta);
    }
    if (type == 'GIF' || msg.fileType == 'GIF') {
      return _buildGifCard(context, meta);
    }
    return const SizedBox.shrink();
  }

  Widget _buildGifCard(BuildContext context, Map<String, dynamic> meta) {
    final url = chat.resolveMediaUrl((meta['url'] as String?) ?? msg.fileUrl);
    if (url == null || url.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240, maxHeight: 200),
              child: Image.network(url, fit: BoxFit.cover),
            ),
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const Text(
                  'GIF',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStickerCard(BuildContext context, Map<String, dynamic> meta) {
    final imgUrl = chat.resolveMediaUrl(
      (meta['imageUrl'] as String?) ?? msg.fileUrl,
    );
    final label = (meta['label'] as String?) ?? msg.content;
    final emoji = meta['emoji'] as String?;

    if (imgUrl != null && imgUrl.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.network(
              imgUrl,
              width: 120,
              height: 120,
              fit: BoxFit.contain,
            ),
          ),
          if (label.isNotEmpty)
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isMe ? Colors.white : AppColors.textMain(context),
              ),
            ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.white.withValues(alpha: 0.16)
            : const Color(0xFFECF9F1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMe
              ? Colors.white30
              : AppColors.accentEmerald.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        children: [
          if (emoji != null && emoji.isNotEmpty)
            Text(emoji, style: const TextStyle(fontSize: 36)),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: isMe ? Colors.white : AppColors.accentEmerald,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard(BuildContext context, Map<String, dynamic> meta) {
    final lat = (meta['lat'] as num?)?.toDouble() ?? 0.0;
    final lng = (meta['lng'] as num?)?.toDouble() ?? 0.0;
    final label = (meta['label'] as String?) ?? 'Shared location';
    final address = (meta['address'] as String?) ?? '';

    return Container(
      width: 230,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.white.withValues(alpha: 0.14)
            : AppColors.inputFill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 16,
                backgroundColor: Color(0xFF059669),
                child: Icon(
                  Icons.location_on_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: isMe
                            ? Colors.white
                            : AppColors.textMain(context),
                      ),
                    ),
                    if (address.isNotEmpty)
                      Text(
                        address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: isMe
                              ? Colors.white70
                              : AppColors.textMuted(context),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () {
              final uri = Uri.parse(
                'https://www.google.com/maps?q=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}',
              );
              launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.open_in_new_rounded,
                  size: 13,
                  color: isMe ? Colors.white : AppColors.accentEmerald,
                ),
                const SizedBox(width: 4),
                Text(
                  'Open in Maps',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isMe ? Colors.white : AppColors.accentEmerald,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactCard(BuildContext context, Map<String, dynamic> meta) {
    final fullName = (meta['fullName'] as String?) ?? msg.content;
    final username = (meta['username'] as String?) ?? '';
    final contactUserId = (meta['userId'] as String?) ?? '';

    return Container(
      width: 230,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.white.withValues(alpha: 0.14)
            : AppColors.inputFill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.accentEmerald,
                child: Text(
                  fullName.isNotEmpty ? fullName[0].toUpperCase() : 'P',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: isMe
                            ? Colors.white
                            : AppColors.textMain(context),
                      ),
                    ),
                    if (username.isNotEmpty)
                      Text(
                        '@$username',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: isMe
                              ? Colors.white70
                              : AppColors.textMuted(context),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (contactUserId.isNotEmpty &&
              contactUserId != chat.circleMe?.userId &&
              onOpenDirectPeer != null) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: onOpenDirectPeer,
              child: Text(
                'Message Peer',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isMe ? Colors.white : AppColors.accentEmerald,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPollCard(BuildContext context, ChatPollModel poll) {
    return Container(
      width: 256,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.white.withValues(alpha: 0.14)
            : AppColors.inputFill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.poll_rounded,
                size: 14,
                color: isMe ? Colors.white : AppColors.accentEmerald,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  poll.isClosed
                      ? 'Poll closed · ${poll.totalVotes} votes'
                      : '${poll.allowMultiple ? 'Multiple' : 'Single'} choice · ${poll.totalVotes} votes',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isMe ? Colors.white70 : AppColors.textMuted(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            poll.question,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: isMe ? Colors.white : AppColors.textMain(context),
            ),
          ),
          const SizedBox(height: 8),
          ...poll.options.map((opt) {
            final pct = poll.totalVotes > 0
                ? ((opt.voteCount / poll.totalVotes) * 100).round()
                : 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: poll.isClosed
                    ? null
                    : () => chat.votePoll(
                        messageId: msg.id,
                        pollId: poll.id,
                        optionId: opt.id,
                      ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: opt.votedByMe
                        ? AppColors.accentEmerald.withValues(
                            alpha: isMe ? 0.38 : 0.16,
                          )
                        : (isMe
                              ? Colors.white.withValues(alpha: 0.12)
                              : AppColors.card(context)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: opt.votedByMe
                          ? (isMe ? Colors.white : AppColors.accentEmerald)
                          : AppColors.cardBorder(context),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (opt.votedByMe) ...[
                        Icon(
                          Icons.check_circle_rounded,
                          size: 14,
                          color: isMe ? Colors.white : AppColors.accentEmerald,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          opt.text,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: opt.votedByMe
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isMe
                                ? Colors.white
                                : AppColors.textMain(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$pct% (${opt.voteCount})',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isMe
                              ? Colors.white70
                              : AppColors.textMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          if (!poll.isClosed && msg.senderId == chat.circleMe?.userId)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () =>
                    chat.closePoll(messageId: msg.id, pollId: poll.id),
                child: Text(
                  'Close poll',
                  style: TextStyle(
                    fontSize: 11,
                    color: isMe ? Colors.white70 : AppColors.textMuted(context),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
