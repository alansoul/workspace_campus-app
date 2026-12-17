// ============================================================================
// rich_media_sheets.dart
// Purpose: Attachment bottom sheets, creation dialogs, and rich chat card UIs.
// Role in app: Used by the chat composer to pick/upload media, documents,
//              locations, contacts, polls, and stickers, and by chat message
//              bubbles to render rich cards (GIF, sticker, location, contact,
//              poll, payment request, and event).
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/device_file_picker_helper.dart';
import '../../../../core/utils/device_location_helper.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';
import 'campus_map_viewer_screen.dart';
import 'commerce_event_widgets.dart';

/// Opens the "Share to Northstar Circle" modal bottom sheet with all attachment options.
///
/// Uses `chat` to upload files or send rich messages, toggles `setUploading` during
/// file transfers, optionally attaches `replyToId`, and calls `onSentClearReply`
/// once a message is sent.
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
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetCtx).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle indicator at the top of the bottom sheet.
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
              LayoutBuilder(
                builder: (ctx, box) {
                  // Responsive breakpoint: 5 columns on wide screens (>= 500px), 4 on narrow phones.
                  final cols = box.maxWidth >= 500 ? 5 : 4;
                  final tileWidth =
                      (box.maxWidth - (cols - 1) * 10) / cols;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 14,
                    children: [
                      // Media and file attachments (Gallery, Camera, Document).
                      SizedBox(
                        width: tileWidth,
                        child: _TrayOption(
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
                      ),
                      SizedBox(
                        width: tileWidth,
                        child: _TrayOption(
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
                      ),
                      SizedBox(
                        width: tileWidth,
                        child: _TrayOption(
                          icon: Icons.description_rounded,
                          label: 'Document',
                          color: const Color(0xFF7C3AED),
                          onTap: () async {
                            Navigator.of(sheetCtx).pop();
                            await _showDocumentSheet(
                              context: context,
                              chat: chat,
                              setUploading: setUploading,
                              replyToId: replyToId,
                              onSentClearReply: onSentClearReply,
                            );
                          },
                        ),
                      ),
                      // Campus sharing actions (Location, Contact, Poll).
                      SizedBox(
                        width: tileWidth,
                        child: _TrayOption(
                          icon: Icons.location_on_rounded,
                          label: 'Location',
                          color: const Color(0xFF059669),
                          onTap: () async {
                            Navigator.of(sheetCtx).pop();
                            await showLocationShareSheet(
                              context: context,
                              chat: chat,
                              replyToId: replyToId,
                              onSentClearReply: onSentClearReply,
                            );
                          },
                        ),
                      ),
                      SizedBox(
                        width: tileWidth,
                        child: _TrayOption(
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
                      ),
                      SizedBox(
                        width: tileWidth,
                        child: _TrayOption(
                          icon: Icons.poll_rounded,
                          label: 'Poll',
                          color: const Color(0xFFD97706),
                          onTap: () async {
                            Navigator.of(sheetCtx).pop();
                            await _showPollSheet(context: context, chat: chat);
                          },
                        ),
                      ),
                      // Commerce, events, and custom sticker options.
                      SizedBox(
                        width: tileWidth,
                        child: _TrayOption(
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
                      ),
                      SizedBox(
                        width: tileWidth,
                        child: _TrayOption(
                          icon: Icons.event_rounded,
                          label: 'Event',
                          color: const Color(0xFF4F46E5),
                          onTap: () async {
                            Navigator.of(sheetCtx).pop();
                            await showCreateEventDialog(context: context, chat: chat);
                          },
                        ),
                      ),
                      SizedBox(
                        width: tileWidth,
                        child: _TrayOption(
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
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Circular icon tile with a label shown inside the attachment tray grid.
class _TrayOption extends StatelessWidget {
  /// Icon rendered inside the circular colored badge.
  final IconData icon;

  /// Short single-line caption displayed beneath the badge.
  final String label;

  /// Background fill color of the circular icon badge.
  final Color color;

  /// Callback invoked when the user taps this attachment option.
  final VoidCallback onTap;

  /// Creates an attachment tray option tile.
  const _TrayOption({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  /// Builds the circular icon badge stacked above its truncated label.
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

/// Asks the user to choose Photo or Video, picks from the gallery, and uploads it.
Future<void> _pickAndUploadGallery({
  required BuildContext context,
  required ChatService chat,
  required ValueChanged<bool> setUploading,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  // Prompt the user to choose between picking a still image or a video clip.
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
    // Open the device gallery picker (compressing photos to 85% JPEG quality).
    final picker = ImagePicker();
    final XFile? picked = kind == 'video'
        ? await picker.pickVideo(source: ImageSource.gallery)
        : await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!context.mounted) return;
    // Toggle uploading state and send the file bytes with an explicit media type.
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
    // Show a fallback SnackBar if gallery access or reading the file fails.
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not pick media: $e')));
    }
  } finally {
    if (context.mounted) setUploading(false);
  }
}

/// Opens a bottom sheet letting the user pick Rear/Front camera and take a photo or video.
Future<void> showCameraOptionsSheet({
  required BuildContext context,
  required ChatService chat,
  required ValueChanged<bool> setUploading,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  // Default to the rear camera; updated locally inside the StatefulBuilder.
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
              // Camera lens selector (Back vs. Front).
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
              // Capture actions: still photo (outlined) or video recording (filled).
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

/// Captures a photo or up to 2-minute video from `device` and uploads it to `chat`.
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
    // Launch the native camera UI for photo or capped 2-minute video capture.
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
    // Upload the captured media bytes and surface any error in a SnackBar.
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
    // Show a fallback SnackBar if the camera is unavailable or fails.
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Camera unavailable: $e')));
    }
  } finally {
    if (context.mounted) setUploading(false);
  }
}

/// Opens a dialog to upload a local device file or send an external document link.
Future<void> _showDocumentSheet({
  required BuildContext context,
  required ChatService chat,
  ValueChanged<bool>? setUploading,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  final titleCtrl = TextEditingController();
  final linkCtrl = TextEditingController();
  bool uploadingFile = false;
  String? errorMsg;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Share Document or File',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Option 1: Pick a file from device storage and upload its bytes.
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: uploadingFile
                    ? null
                    : () async {
                        setDialogState(() {
                          errorMsg = null;
                          uploadingFile = true;
                        });
                        try {
                          final picked = await pickDeviceFile(
                            dialogTitle: 'Select document or media from device',
                          );
                          if (picked == null) {
                            if (ctx.mounted) {
                              setDialogState(() => uploadingFile = false);
                            }
                            return;
                          }
                          setUploading?.call(true);
                          final err = await chat.uploadAndSendAttachment(
                            bytes: picked.bytes,
                            fileName: picked.name,
                            replyToId: replyToId,
                          );
                          setUploading?.call(false);
                          if (!ctx.mounted) return;
                          if (err != null) {
                            setDialogState(() {
                              uploadingFile = false;
                              errorMsg = err;
                            });
                          } else {
                            onSentClearReply?.call();
                            Navigator.of(ctx).pop();
                          }
                        } catch (e) {
                          setUploading?.call(false);
                          if (ctx.mounted) {
                            setDialogState(() {
                              uploadingFile = false;
                              errorMsg = e.toString();
                            });
                          }
                        }
                      },
                icon: uploadingFile
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.upload_file_rounded),
                label: Text(
                  uploadingFile
                      ? 'Uploading file...'
                      : 'Select File from Device (PDF, Docs, Media)',
                ),
              ),
              const SizedBox(height: 14),
              // Divider separating device upload from the manual link fallback.
              Row(
                children: [
                  Expanded(child: Divider(color: AppColors.cardBorder(ctx))),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('OR PASTE LINK', style: TextStyle(fontSize: 10.5)),
                  ),
                  Expanded(child: Divider(color: AppColors.cardBorder(ctx))),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Document name',
                  hintText: 'e.g. Lab-Report-Week6.pdf',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: linkCtrl,
                decoration: const InputDecoration(
                  labelText: 'Document URL (Drive / PDF)',
                  hintText: 'https://...',
                  isDense: true,
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 10),
                Text(
                  errorMsg!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: uploadingFile ? null : () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: uploadingFile
                ? null
                : () async {
                    // Send a FILE message with the entered title and optional URL.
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
            child: const Text('Send Link'),
          ),
        ],
      ),
    ),
  );
  // Dispose dialog controllers after the modal closes.
  titleCtrl.dispose();
  linkCtrl.dispose();
}

/// Opens a sheet to pick a GPS/landmark/coordinate pin and send it to chats or peers.
///
/// Supports `preselectedUsers` when launched from a contact/directory flow and
/// `initialLocation` when forwarding or re-sharing an existing location card.
Future<void> showLocationShareSheet({
  required BuildContext context,
  required ChatService chat,
  String? replyToId,
  VoidCallback? onSentClearReply,
  List<CircleSearchUserModel> preselectedUsers = const [],
  Map<String, dynamic>? initialLocation,
}) async {
  // Default campus landmarks used both as quick presets and offline search fallbacks.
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

  final hasActiveChannel = chat.currentChannel != null;
  // Open directly on the coordinate/link tab when re-sharing an existing pin.
  int modeIndex = initialLocation != null
      ? 2
      : 0; // 0: My, 1: Search, 2: Coords
  double? selectedLat = (initialLocation?['lat'] as num?)?.toDouble();
  double? selectedLng = (initialLocation?['lng'] as num?)?.toDouble();
  int? accuracyMeters = (initialLocation?['accuracyMeters'] as num?)?.toInt();
  bool isLivePin = initialLocation?['isLive'] == true;
  String sourceTag = isLivePin ? 'device_gps' : 'selected_pin';
  bool locating = false;
  bool searchingPlaces = false;
  bool searchingUsers = false;
  bool sending = false;
  String? statusError;
  bool includeCurrentChat =
      hasActiveChannel && preselectedUsers.isEmpty && initialLocation == null;

  final labelCtrl = TextEditingController(
    text: initialLocation?['label']?.toString() ?? 'My Current Location',
  );
  final addressCtrl = TextEditingController(
    text: initialLocation?['address']?.toString() ?? '',
  );
  final placeSearchCtrl = TextEditingController();
  final manualInputCtrl = TextEditingController();
  final latCtrl = TextEditingController(
    text: selectedLat != null ? selectedLat.toString() : '',
  );
  final lngCtrl = TextEditingController(
    text: selectedLng != null ? selectedLng.toString() : '',
  );
  final userSearchCtrl = TextEditingController();

  List<Map<String, dynamic>> placeResults = [
    for (final p in presets)
      {
        'label': p.label,
        'address': p.address,
        'lat': p.lat,
        'lng': p.lng,
        'source': 'landmark',
      },
  ];
  final selectedRecipients = <CircleSearchUserModel>[...preselectedUsers];
  Timer? placeDebounce;
  Timer? userDebounce;
  bool usersBootstrapped = false;

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.card(context),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        // Bootstrap the peer directory once on first build so recipient search is ready.
        if (!usersBootstrapped) {
          usersBootstrapped = true;
          unawaited(
            chat.searchUsers('').then((_) {
              if (ctx.mounted) setModalState(() {});
            }),
          );
        }

        // Helper: records the chosen coordinates and updates all editable pin fields.
        void selectPin({
          required String label,
          required String address,
          required double lat,
          required double lng,
          required bool live,
          int? accuracy,
          required String source,
        }) {
          setModalState(() {
            selectedLat = lat;
            selectedLng = lng;
            isLivePin = live;
            accuracyMeters = accuracy;
            sourceTag = source;
            statusError = null;
            labelCtrl.text = label;
            addressCtrl.text = address;
            latCtrl.text = lat.toStringAsFixed(6);
            lngCtrl.text = lng.toStringAsFixed(6);
          });
        }

        // Helper: detects live device coordinates and falls back to server IP geolocation.
        Future<void> detectMyLocation() async {
          setModalState(() {
            locating = true;
            statusError = null;
          });
          DeviceLocationFix? fix = await detectDeviceLocation(dio: chat.dio);
          if (fix == null) {
            // Fall back to server-side IP geolocation when device GPS/OS location is unavailable.
            final serverIp = await chat.detectIpLocation();
            final lat = (serverIp?['lat'] as num?)?.toDouble();
            final lng = (serverIp?['lng'] as num?)?.toDouble();
            if (lat != null && lng != null && isValidLatLng(lat, lng)) {
              fix = DeviceLocationFix(
                lat: lat,
                lng: lng,
                accuracyMeters:
                    (serverIp?['accuracyMeters'] as num?)?.toDouble(),
                source: 'server_ip_geolocation',
                suggestedLabel: serverIp?['label']?.toString(),
                suggestedAddress: serverIp?['address']?.toString(),
              );
            }
          }
          if (!ctx.mounted) return;
          if (fix == null) {
            setModalState(() {
              locating = false;
              statusError = 'GPS/Windows location unavailable. Search any city or paste coordinates/Maps link.';
            });
            return;
          }
          // Best-effort reverse geocode to replace generic coordinates with a readable address.
          var resolvedLabel = fix.suggestedLabel ?? 'My Current Live Location';
          var resolvedAddr = fix.suggestedAddress ?? 'Detected from device';
          final rev = await chat.reverseLocation(fix.lat, fix.lng);
          if (rev != null) {
            final revLabel = rev['label']?.toString().trim();
            final revAddr = rev['address']?.toString().trim();
            if (revLabel != null && revLabel.isNotEmpty) {
              resolvedLabel = revLabel;
            }
            if (revAddr != null && revAddr.isNotEmpty) {
              resolvedAddr = revAddr;
            }
          }
          if (!ctx.mounted) return;
          selectPin(
            label: resolvedLabel,
            address: resolvedAddr,
            lat: fix.lat,
            lng: fix.lng,
            live: true,
            accuracy: fix.accuracyMeters?.round(),
            source: fix.source,
          );
          setModalState(() => locating = false);
        }

        // Helper: debounces place search queries and parses pasted coordinates/map URLs first.
        void runPlaceQuery(String q) {
          placeDebounce?.cancel();
          placeDebounce = Timer(const Duration(milliseconds: 280), () async {
            if (!ctx.mounted) return;
            final direct = parseCoordinatesOrMapUrl(q);
            if (direct != null) {
              final rev = await chat.reverseLocation(direct.lat, direct.lng);
              if (!ctx.mounted) return;
              setModalState(() {
                placeResults = [
                  {
                    'label':
                        rev?['label']?.toString() ??
                        'Pinned (${direct.lat.toStringAsFixed(4)}, ${direct.lng.toStringAsFixed(4)})',
                    'address':
                        rev?['address']?.toString() ??
                        '${direct.lat}, ${direct.lng}',
                    'lat': direct.lat,
                    'lng': direct.lng,
                    'source': 'coordinates',
                  },
                ];
                searchingPlaces = false;
              });
              return;
            }
            setModalState(() => searchingPlaces = true);
            final hits = await chat.searchLocations(q);
            if (!ctx.mounted) return;
            setModalState(() {
              searchingPlaces = false;
              if (hits.isNotEmpty) {
                placeResults = hits;
              } else {
                // Fall back to filtering preset campus landmarks if remote search yields no matches.
                final ql = q.trim().toLowerCase();
                placeResults = [
                  for (final p in presets)
                    if (ql.isEmpty ||
                        p.label.toLowerCase().contains(ql) ||
                        p.address.toLowerCase().contains(ql))
                      {
                        'label': p.label,
                        'address': p.address,
                        'lat': p.lat,
                        'lng': p.lng,
                        'source': 'landmark',
                      },
                ];
              }
            });
          });
        }

        // Allow sending once a valid pin or >= 2-char place query and >= 1 recipient exist.
        final typedSearchPlace = modeIndex == 1 ? placeSearchCtrl.text.trim() : '';
        final hasValidPin =
            selectedLat != null &&
            selectedLng != null &&
            isValidLatLng(selectedLat!, selectedLng!);
        final canSend =
            (hasValidPin || typedSearchPlace.length >= 2) &&
            (includeCurrentChat || selectedRecipients.isNotEmpty) &&
            !sending;

        final maxHeight = MediaQuery.of(ctx).size.height * 0.90;

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              14,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 14,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sheet header with pin icon, subtitle, and dismiss button.
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFF059669),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Share Location',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'My GPS location or any place worldwide to anyone',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Mode switcher: 0 = GPS/Presets, 1 = Place search, 2 = Coordinates/URL.
                          SegmentedButton<int>(
                            segments: const [
                              ButtonSegment(value: 0, label: Text('My Location')),
                              ButtonSegment(value: 1, label: Text('Any Place')),
                              ButtonSegment(value: 2, label: Text('Coords / Link')),
                            ],
                            selected: {modeIndex},
                            onSelectionChanged: (s) =>
                                setModalState(() => modeIndex = s.first),
                          ),
                          const SizedBox(height: 12),

                  if (modeIndex == 0) ...[
                    // Mode 0: Current GPS button plus quick campus landmark presets.
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                        ),
                        onPressed: locating ? null : detectMyLocation,
                        icon: locating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.my_location_rounded),
                        label: Text(
                          locating
                              ? 'Detecting Current Location...'
                              : 'Use My Current Location',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Quick Campus Landmarks',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...presets.map(
                      (loc) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          radius: 16,
                          backgroundColor: Color(0xFF059669),
                          child: Icon(
                            Icons.location_on_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                        title: Text(
                          loc.label,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          loc.address,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onTap: () => selectPin(
                          label: loc.label,
                          address: loc.address,
                          lat: loc.lat,
                          lng: loc.lng,
                          live: false,
                          source: 'landmark',
                        ),
                      ),
                    ),
                  ] else if (modeIndex == 1) ...[
                    // Mode 1: Debounced place search field and clickable location results.
                    TextField(
                      controller: placeSearchCtrl,
                      onChanged: runPlaceQuery,
                      decoration: InputDecoration(
                        hintText: 'Search city, street, cafe, or paste Google Maps URL...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (searchingPlaces)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else
                      ...placeResults.take(6).map((item) {
                        final lat = (item['lat'] as num?)?.toDouble() ?? 0;
                        final lng = (item['lng'] as num?)?.toDouble() ?? 0;
                        final lbl = (item['label'] ?? 'Place').toString();
                        final addr = (item['address'] ?? '').toString();
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            radius: 16,
                            backgroundColor: Color(0xFF059669),
                            child: Icon(
                              Icons.place_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                          title: Text(
                            lbl,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            addr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Text(
                            '${lat.toStringAsFixed(2)}, ${lng.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontFamily: 'monospace',
                            ),
                          ),
                          onTap: () => selectPin(
                            label: lbl,
                            address: addr,
                            lat: lat,
                            lng: lng,
                            live: false,
                            source: (item['source'] ?? 'nominatim').toString(),
                          ),
                        );
                      }),
                  ] else ...[
                    // Mode 2: Google Maps URL parser and manual latitude/longitude inputs.
                    TextField(
                      controller: manualInputCtrl,
                      onChanged: (val) {
                        final parsed = parseCoordinatesOrMapUrl(val);
                        if (parsed != null) {
                          selectPin(
                            label: labelCtrl.text.trim().isNotEmpty
                                ? labelCtrl.text.trim()
                                : 'Pinned Location',
                            address: addressCtrl.text.trim().isNotEmpty
                                ? addressCtrl.text.trim()
                                : '${parsed.lat}, ${parsed.lng}',
                            lat: parsed.lat,
                            lng: parsed.lng,
                            live: false,
                            source: 'map_link',
                          );
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Paste Google Maps URL or "lat, lng"',
                        hintText: '28.6139, 77.2090',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: latCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Latitude',
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: lngCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Longitude',
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () {
                            final lat = double.tryParse(latCtrl.text.trim());
                            final lng = double.tryParse(lngCtrl.text.trim());
                            if (lat == null ||
                                lng == null ||
                                !isValidLatLng(lat, lng)) {
                              setModalState(() {
                                statusError = 'Enter valid lat (-90..90) and lng (-180..180).';
                              });
                              return;
                            }
                            selectPin(
                              label: labelCtrl.text.trim().isNotEmpty
                                  ? labelCtrl.text.trim()
                                  : 'Pinned Location',
                              address: addressCtrl.text.trim().isNotEmpty
                                  ? addressCtrl.text.trim()
                                  : '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                              lat: lat,
                              lng: lng,
                              live: false,
                              source: 'manual_coords',
                            );
                          },
                          child: const Text('Set'),
                        ),
                      ],
                    ),
                  ],

                  // Inline error banner for invalid coordinates or failed location lookup.
                  if (statusError != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        statusError!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],

                  // Active pin summary card with map preview button and editable title/address.
                  if (selectedLat != null && selectedLng != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF059669).withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF059669)
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                isLivePin
                                    ? 'Live Pin${accuracyMeters != null ? " (±${accuracyMeters}m)" : ""}'
                                    : 'Selected Pin',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF059669),
                                ),
                              ),
                              const Spacer(),
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(48, 24),
                                ),
                                onPressed: () {
                                  openCampusMapViewer(
                                    context,
                                    lat: selectedLat!,
                                    lng: selectedLng!,
                                    label: labelCtrl.text.trim().isNotEmpty
                                        ? labelCtrl.text.trim()
                                        : 'Location Preview',
                                    address: addressCtrl.text.trim(),
                                  );
                                },
                                child: const Text(
                                  'Preview Map',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                              ),
                            ],
                          ),
                          TextField(
                            controller: labelCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Location title',
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: addressCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Address / meeting note',
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 10),
                  // Recipient selector: current chat, peer search, chips, and directory list.
                  const Text(
                    'Send To (This Chat or Any Person)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  if (hasActiveChannel)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: includeCurrentChat,
                      onChanged: (v) =>
                          setModalState(() => includeCurrentChat = v ?? false),
                      title: Text(
                        'Current conversation (${chat.currentChannel?.name ?? "Chat"})',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  TextField(
                    controller: userSearchCtrl,
                    onChanged: (val) {
                      userDebounce?.cancel();
                      userDebounce = Timer(
                        const Duration(milliseconds: 220),
                        () async {
                          if (!ctx.mounted) return;
                          setModalState(() => searchingUsers = true);
                          await chat.searchUsers(val.trim());
                          if (!ctx.mounted) return;
                          setModalState(() => searchingUsers = false);
                        },
                      );
                    },
                    decoration: InputDecoration(
                      hintText: 'Search any person by name or @username...',
                      prefixIcon: const Icon(Icons.person_search_rounded),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  if (selectedRecipients.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: selectedRecipients
                          .map(
                            (u) => InputChip(
                              label: Text(
                                u.fullName,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              onDeleted: () => setModalState(
                                () => selectedRecipients.removeWhere(
                                  (x) => x.id == u.id,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  if (searchingUsers)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  ...chat.directoryUsers.take(6).map((u) {
                    final picked = selectedRecipients.any((x) => x.id == u.id);
                    return CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: picked,
                      onChanged: (_) {
                        setModalState(() {
                          if (picked) {
                            selectedRecipients.removeWhere((x) => x.id == u.id);
                          } else {
                            selectedRecipients.add(u);
                          }
                        });
                      },
                      title: Text(
                        u.fullName,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: u.username.trim().isNotEmpty
                          ? Text(
                              '@${u.username}',
                              style: const TextStyle(fontSize: 11),
                            )
                          : null,
                    );
                  }),

                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
                  const SizedBox(height: 10),
                  // Footer actions: Cancel and Send Location.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF008069),
                        ),
                        onPressed: canSend
                            ? () async {
                                setModalState(() {
                                  sending = true;
                                  statusError = null;
                                });
                                double? targetLat = selectedLat;
                                double? targetLng = selectedLng;
                                String targetLabel = labelCtrl.text.trim();
                                String targetAddress = addressCtrl.text.trim();
                                bool targetLive = isLivePin;
                                int? targetAcc = accuracyMeters;
                                String targetSource = sourceTag;

                                final typed = modeIndex == 1
                                    ? placeSearchCtrl.text.trim()
                                    : '';
                                final isCampusDefault =
                                    targetLat != null &&
                                    targetLng != null &&
                                    (targetLat - presets.first.lat).abs() < 0.0002 &&
                                    (targetLng - presets.first.lng).abs() < 0.0002;
                                // If the user typed a place query without tapping a result, resolve it before sending.
                                if (typed.length >= 2 &&
                                    (targetLat == null ||
                                        targetLng == null ||
                                        (isCampusDefault &&
                                            targetLabel.toLowerCase() !=
                                                presets.first.label.toLowerCase()))) {
                                  final direct = parseCoordinatesOrMapUrl(typed);
                                  if (direct != null) {
                                    targetLat = direct.lat;
                                    targetLng = direct.lng;
                                    targetLive = false;
                                    targetAcc = null;
                                    targetSource = 'coordinates';
                                    if (targetLabel.isEmpty ||
                                        targetLabel == 'My Current Location' ||
                                        targetLabel == presets.first.label) {
                                      targetLabel =
                                          'Pinned (${direct.lat.toStringAsFixed(4)}, ${direct.lng.toStringAsFixed(4)})';
                                    }
                                  } else {
                                    final hits = await chat.searchLocations(typed);
                                    if (!ctx.mounted) return;
                                    if (hits.isNotEmpty) {
                                      targetLat = (hits.first['lat'] as num).toDouble();
                                      targetLng = (hits.first['lng'] as num).toDouble();
                                      targetLabel =
                                          hits.first['label']?.toString() ?? typed;
                                      targetAddress =
                                          hits.first['address']?.toString() ??
                                          targetAddress;
                                      targetLive = false;
                                      targetAcc = null;
                                      targetSource =
                                          hits.first['source']?.toString() ??
                                          'nominatim';
                                    } else {
                                      setModalState(() {
                                        sending = false;
                                        statusError =
                                            'Could not find coordinates for "$typed". Pick a place or enter coordinates.';
                                      });
                                      return;
                                    }
                                  }
                                }

                                // Reject invalid or missing coordinates before sending the message.
                                if (targetLat == null ||
                                    targetLng == null ||
                                    !isValidLatLng(targetLat, targetLng)) {
                                  setModalState(() {
                                    sending = false;
                                    statusError =
                                        'Pick a location or search any city first.';
                                  });
                                  return;
                                }

                                final res = await chat.sendLocationShare(
                                  label: targetLabel.isNotEmpty
                                      ? targetLabel
                                      : 'Shared Location',
                                  address: targetAddress,
                                  lat: targetLat,
                                  lng: targetLng,
                                  isLive: targetLive,
                                  accuracyMeters: targetAcc,
                                  source: targetSource,
                                  includeCurrentChannel: includeCurrentChat,
                                  recipientUserIds: selectedRecipients
                                      .map((u) => u.id)
                                      .toList(),
                                  replyToId: replyToId,
                                );
                                if (!ctx.mounted) return;
                                setModalState(() => sending = false);
                                if (res.error != null) {
                                  setModalState(() => statusError = res.error);
                                } else {
                                  onSentClearReply?.call();
                                  Navigator.of(ctx).pop();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Location sent to ${res.sentCount} conversation(s).',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              }
                            : null,
                        icon: sending
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 16),
                        label: Text(
                          selectedRecipients.isNotEmpty
                              ? 'Send (${selectedRecipients.length + (includeCurrentChat ? 1 : 0)})'
                              : 'Send Location',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  // Clean up debounce timers and form controllers after the modal closes.
  placeDebounce?.cancel();
  userDebounce?.cancel();
  labelCtrl.dispose();
  addressCtrl.dispose();
  placeSearchCtrl.dispose();
  manualInputCtrl.dispose();
  latCtrl.dispose();
  lngCtrl.dispose();
  userSearchCtrl.dispose();
}

/// Opens a searchable peer list sheet and sends the chosen user as a `CONTACT` message.
Future<void> _showContactSheet({
  required BuildContext context,
  required ChatService chat,
  String? replyToId,
  VoidCallback? onSentClearReply,
}) async {
  // Fetch initial directory results before opening the sheet.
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
      builder: (ctx, setModalState) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.78,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              14,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Share Peer Contact',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              // Live peer search input updating `chat.directoryUsers`.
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
              // Empty state or peer list; tapping a peer sends their contact card immediately.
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
    ),
  );
  searchCtrl.dispose();
}

/// Opens a bottom sheet to compose and publish a poll in `chat.currentChannel`.
Future<void> _showPollSheet({
  required BuildContext context,
  required ChatService chat,
}) async {
  // A poll can only be posted inside an active channel.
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
              // Editable poll options (minimum 2, up to 6 via "Add option").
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
                          // Require a non-empty question and at least two filled options.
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

/// Opens a dialog to pick an image, save it as a custom sticker, and send it to `chat`.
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
                      // Upload image bytes first, register the custom sticker, then send it.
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

/// Renders rich message content cards (payments, events, polls, locations, contacts, stickers, GIFs).
class RichMessageCardWidget extends StatelessWidget {
  /// Chat service used to resolve media URLs and handle poll/payment/event actions.
  final ChatService chat;

  /// Chat message whose `messageType` and metadata drive the rendered card.
  final ChatMessageModel msg;

  /// Whether this message was sent by the current user (adjusts bubble contrast).
  final bool isMe;

  /// Optional callback triggered when tapping "Message Peer" on a contact card.
  final VoidCallback? onOpenDirectPeer;

  /// Creates a rich message card widget for `msg`.
  const RichMessageCardWidget({
    super.key,
    required this.chat,
    required this.msg,
    required this.isMe,
    this.onOpenDirectPeer,
  });

  /// Returns `true` when this message type replaces plain-text body rendering with a card.
  bool get handlesBodySuppression => const {
    'GIF',
    'STICKER',
    'LOCATION',
    'CONTACT',
    'POLL',
    'PAYMENT_REQUEST',
    'EVENT',
  }.contains(msg.messageType.toUpperCase());

  /// Dispatches rendering to the matching rich-card builder based on `msg.messageType`.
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
      return FlutterEventCardWidget(chat: chat, event: msg.eventCard!);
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

  /// Builds an inline GIF preview card with a bottom-left `GIF` badge overlay.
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

  /// Builds a sticker bubble showing either a network image or an emoji sticker badge.
  Widget _buildStickerCard(BuildContext context, Map<String, dynamic> meta) {
    final imgUrl = chat.resolveMediaUrl(
      (meta['imageUrl'] as String?) ?? msg.fileUrl,
    );
    final label = (meta['label'] as String?) ?? msg.content;
    final emoji = meta['emoji'] as String?;

    // Render image-based custom stickers directly; otherwise fall back to an emoji card.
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

  /// Builds a shared location pin card with optional `LIVE` badge and quick actions.
  Widget _buildLocationCard(BuildContext context, Map<String, dynamic> meta) {
    final lat = (meta['lat'] as num?)?.toDouble() ?? 0.0;
    final lng = (meta['lng'] as num?)?.toDouble() ?? 0.0;
    final label = (meta['label'] as String?) ?? 'Shared location';
    final address = (meta['address'] as String?) ?? '';
    final isLivePin = meta['isLive'] == true;
    final accMeters = (meta['accuracyMeters'] as num?)?.toInt();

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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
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
                        ),
                        if (isLivePin)
                          Container(
                            margin: const EdgeInsets.only(left: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isMe
                                  ? Colors.white24
                                  : const Color(0xFF059669)
                                        .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              accMeters != null
                                  ? 'LIVE ±${accMeters}m'
                                  : 'LIVE',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: isMe
                                    ? Colors.white
                                    : const Color(0xFF059669),
                              ),
                            ),
                          ),
                      ],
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
                    Text(
                      '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                      style: TextStyle(
                        fontSize: 10,
                        fontFamily: 'monospace',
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
          // Quick actions: open interactive campus map, copy coordinates, or forward pin.
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () {
                    openCampusMapViewer(
                      context,
                      lat: lat,
                      lng: lng,
                      label: label,
                      address: address,
                    );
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
                        'Maps',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isMe ? Colors.white : AppColors.accentEmerald,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text:
                            '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}',
                      ),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Coordinates copied to clipboard.'),
                        ),
                      );
                    }
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.copy_rounded,
                        size: 13,
                        color: isMe ? Colors.white70 : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Copy',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isMe
                              ? Colors.white70
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () {
                    showLocationShareSheet(
                      context: context,
                      chat: chat,
                      initialLocation: {
                        'label': label,
                        'address': address,
                        'lat': lat,
                        'lng': lng,
                        'isLive': isLivePin,
                        'accuracyMeters': accMeters,
                      },
                    );
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.forward_to_inbox_rounded,
                        size: 13,
                        color: isMe ? Colors.white : AppColors.accentEmerald,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Share',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isMe ? Colors.white : AppColors.accentEmerald,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Builds a peer contact card with initials avatar, handle, and optional DM shortcut.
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

  /// Builds an interactive poll card with live percentages, tap-to-vote, and close controls.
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
          // Only the poll creator can close an open poll.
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
