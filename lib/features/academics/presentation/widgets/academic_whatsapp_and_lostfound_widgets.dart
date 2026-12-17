// ============================================================================
// academic_whatsapp_and_lostfound_widgets.dart
// Purpose: Provides the 2-step WhatsApp group chat circular importer dialog
//   (`showWhatsAppGroupImportDialog`) and the interactive campus Lost & Found
//   board (`EnhancedLostFoundBoard`) with photo upload/preview, search, and
//   status/category filtering.
// Role in app: Invoked from the Academics Notices tab and Campus Desk /
//   Resources view (`campus_academics_screen.dart` and
//   `academics_extended_views.dart`). Uses `AcademicsService` for WhatsApp
//   parsing, asset uploads, and Lost & Found reporting/claiming APIs.
// ============================================================================

import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/device_file_picker_helper.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../data/models/academics_models.dart';
import '../../data/services/academics_service.dart';

/// Opens a dialog previewing the photo attached to a `LostFoundModel` item,
/// fetching authorized image bytes with `service.dio` and offering download/browser fallbacks.
Future<void> _showLostFoundPhotoDialog(
  BuildContext context,
  AcademicsService service,
  LostFoundModel item,
) async {
  // Skip opening the modal if the item has no valid photo path.
  final rawUrl = (item.photoUrl ?? '').trim();
  if (rawUrl.isEmpty) return;

  // Authorize the protected upload path before displaying or downloading.
  final authorizedUrl = await service.buildAuthorizedFileUrl(rawUrl);
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: AppColors.card(ctx),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMain(ctx),
                          ),
                        ),
                        Text(
                          '${item.status} · ${item.location}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMuted(ctx),
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => downloadCampusFileSafely(
                      ctx,
                      service.dio,
                      authorizedUrl,
                      fileName: '${item.title.replaceAll(RegExp(r'\s+'), '_')}.jpg',
                    ),
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text('Save'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: Container(
                color: Colors.black,
                alignment: Alignment.center,
                // Fetch image bytes directly via Dio so auth headers apply, with a browser fallback if loading fails.
                child: FutureBuilder<Response<List<int>>>(
                  future: service.dio.get<List<int>>(
                    authorizedUrl,
                    options: Options(responseType: ResponseType.bytes),
                  ),
                  builder: (ctx, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(36),
                        child: CircularProgressIndicator(),
                      );
                    }
                    final bytes = snap.data?.data;
                    // Render zoomable image preview when bytes downloaded cleanly.
                    if (bytes != null && bytes.isNotEmpty) {
                      return InteractiveViewer(
                        child: Image.memory(
                          Uint8List.fromList(bytes),
                          fit: BoxFit.contain,
                        ),
                      );
                    }
                    // Error fallback letting the user open the image URL in an external browser.
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.broken_image_outlined,
                              size: 40, color: Colors.white54),
                          const SizedBox(height: 10),
                          const Text(
                            'Could not load photo preview inside app.',
                            style: TextStyle(color: Colors.white70, fontSize: 12.5),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () => openExternalUrlSafely(
                              ctx,
                              authorizedUrl,
                              label: item.title,
                            ),
                            icon: const Icon(Icons.open_in_new_rounded, size: 16),
                            label: const Text('Open in Browser'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 2-Step WhatsApp Selective Group Chat Importer (Excludes personal/DM chats)
///
/// Step `0` pastes raw chat exports and runs a `previewOnly` scan via `service`;
/// Step `1` lets the user toggle detected campus groups before importing notices, events, and exams.
Future<void> showWhatsAppGroupImportDialog(
  BuildContext context,
  AcademicsService service,
) async {
  // Local modal state shared across the two importer steps inside StatefulBuilder.
  final textCtrl = TextEditingController();
  List<Map<String, dynamic>> detectedGroups = [];
  Set<String> selected = {};
  int excludedCount = 0;
  bool scanning = false;
  int step = 0;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => AlertDialog(
        title: const Text('WhatsApp Group Chat Importer',
            style: TextStyle(fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            // Step 0: paste exported text; Step 1: pick which detected groups to import.
            child: step == 0
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Paste WhatsApp export or multiple group messages below. Personal/DM chats are filtered out automatically so you choose only campus groups.',
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: textCtrl,
                        maxLines: 8,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText:
                              '=== Group: CSE Sem 1 Official ===\n08/12/2026, 09:30 - CR: Exam notice...',
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Detected ${detectedGroups.length} group chat(s) ($excludedCount personal chat(s) excluded):',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      if (detectedGroups.isEmpty)
                        const Text('No multi-member group chats detected.')
                      else
                        ...detectedGroups.map((g) {
                          final gName = (g['name'] ?? '').toString();
                          return CheckboxListTile(
                            dense: true,
                            value: selected.contains(gName),
                            title: Text(gName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 13)),
                            subtitle: Text('${g['messageCount'] ?? 0} messages',
                                style: const TextStyle(fontSize: 11)),
                            onChanged: (v) {
                              setModalState(() {
                                if (v == true) {
                                  selected.add(gName);
                                } else {
                                  selected.remove(gName);
                                }
                              });
                            },
                          );
                        }),
                    ],
                  ),
          ),
        ),
        actions: [
          if (step == 1)
            TextButton(
              onPressed: scanning ? null : () => setModalState(() => step = 0),
              child: const Text('Back'),
            ),
          TextButton(
            onPressed: scanning ? null : () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: scanning
                ? null
                : () async {
                    if (step == 0) {
                      if (textCtrl.text.trim().isEmpty) return;
                      // Preview mode detects multi-member campus groups without writing to the database yet.
                      setModalState(() => scanning = true);
                      final res = await service.parseAndSyncWhatsApp(
                        rawText: textCtrl.text,
                        previewOnly: true,
                      );
                      if (!ctx.mounted) return;
                      final raw = res?['groups'];
                      final groups = raw is List
                          ? raw.whereType<Map<String, dynamic>>().toList()
                          : <Map<String, dynamic>>[];
                      // Select all discovered groups by default and advance to Step 1.
                      setModalState(() {
                        scanning = false;
                        detectedGroups = groups;
                        selected = groups
                            .map((g) => (g['name'] ?? '').toString())
                            .toSet();
                        excludedCount =
                            (res?['personalChatsExcluded'] as num?)?.toInt() ?? 0;
                        step = 1;
                      });
                    } else {
                      // Step 1: commit only the user-checked groups and summarize created items.
                      setModalState(() => scanning = true);
                      final res = await service.parseAndSyncWhatsApp(
                        rawText: textCtrl.text,
                        selectedGroups: selected.toList(),
                        previewOnly: false,
                      );
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Imported ${res?['noticesCreated'] ?? 0} notices, ${res?['eventsCreated'] ?? 0} events, ${res?['examsCreated'] ?? 0} exams',
                            ),
                          ),
                        );
                      }
                    }
                  },
            child: Text(
              scanning
                  ? 'Working...'
                  : step == 0
                      ? 'Scan Group Chats'
                      : 'Import ${selected.length} Group(s)',
            ),
          ),
        ],
      ),
    ),
  );
}

/// Enhanced Lost & Found Board with photos, status/category filters, search & student reporter details
class EnhancedLostFoundBoard extends StatefulWidget {
  /// Creates an `EnhancedLostFoundBoard` connected to `service`.
  const EnhancedLostFoundBoard({
    super.key,
    required this.service,
    required this.defaultReporterName,
  });

  /// Academics service managing Lost & Found items and photo uploads.
  final AcademicsService service;

  /// Pre-filled student name used in the new Lost/Found report form.
  final String defaultReporterName;

  /// Creates the mutable state object tracking active search and chip filters.
  @override
  State<EnhancedLostFoundBoard> createState() => _EnhancedLostFoundBoardState();
}

/// State for `EnhancedLostFoundBoard`, managing filters, search input, and report creation modal.
class _EnhancedLostFoundBoardState extends State<EnhancedLostFoundBoard> {
  /// Active status filter (`'All'`, `'Found'`, `'Lost'`, or `'Claimed'`).
  String _statusFilter = 'All';

  /// Active item category filter (`'All'` or one of `_categories`).
  String _categoryFilter = 'All';

  /// Controller for live free-text search across item title, location, description, and reporter.
  final _searchCtrl = TextEditingController();

  /// Supported Lost & Found item categories shown in the filter dropdown and report modal.
  static const _categories = [
    'All',
    'ID Card',
    'Electronics',
    'Books & Notes',
    'Keys & Wallet',
    'Bags',
    'Other',
  ];

  /// Disposes the search input controller when the widget leaves the tree.
  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Opens a form dialog to report a new lost or found item with an optional uploaded photo.
  Future<void> _openCreateModal() async {
    // Initialize form controllers and temporary upload/submission flags for the dialog.
    final titleCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final nameCtrl = TextEditingController(text: widget.defaultReporterName);
    final contactCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    String status = 'Found';
    String category = 'Electronics';
    String? uploadedPhotoUrl;
    bool uploading = false;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Report Lost or Found Item',
              style: TextStyle(fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: status,
                          decoration: const InputDecoration(labelText: 'Status'),
                          items: const [
                            DropdownMenuItem(value: 'Found', child: Text('Found')),
                            DropdownMenuItem(value: 'Lost', child: Text('Lost')),
                          ],
                          onChanged: (v) {
                            if (v != null) setModalState(() => status = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: category,
                          decoration: const InputDecoration(labelText: 'Category'),
                          items: _categories
                              .where((c) => c != 'All')
                              .map((c) =>
                                  DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => category = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Item Title *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: locCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Location Last Seen / Found *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration:
                        const InputDecoration(labelText: 'Item Description'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Student Reporter Name *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: contactCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Phone / Campus Email'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: detailsCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Extra Student Details (Branch / Hostel)'),
                  ),
                  const SizedBox(height: 12),
                  // Optional photo picker: encodes selected image bytes as base64 and uploads to campus storage.
                  OutlinedButton.icon(
                    onPressed: uploading
                        ? null
                        : () async {
                            final picked = await pickDeviceFile(
                              dialogTitle: 'Select Lost/Found Item Photo',
                              extensions: const ['jpg', 'jpeg', 'png', 'webp'],
                            );
                            if (picked == null) return;
                            setModalState(() => uploading = true);
                            final res =
                                await widget.service.uploadUniversityAsset(
                              kind: 'lost_found_photo',
                              fileName: picked.name,
                              mimeType: picked.name.toLowerCase().endsWith('.png')
                                  ? 'image/png'
                                  : 'image/jpeg',
                              base64Data: base64Encode(picked.bytes),
                            );
                            setModalState(() {
                              uploading = false;
                              uploadedPhotoUrl = res?['fileUrl'] as String?;
                            });
                          },
                    icon: const Icon(Icons.photo_camera_outlined, size: 17),
                    label: Text(
                      uploading
                          ? 'Uploading Photo...'
                          : uploadedPhotoUrl != null
                              ? 'Photo Attached ✓'
                              : 'Attach Photo',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving || uploading
                  ? null
                  : () async {
                      // Require at least a title and location before submitting to the backend.
                      if (titleCtrl.text.trim().isEmpty ||
                          locCtrl.text.trim().isEmpty) {
                        return;
                      }
                      setModalState(() => saving = true);
                      final err = await widget.service.createLostFound(
                        title: titleCtrl.text,
                        location: locCtrl.text,
                        status: status,
                        category: category,
                        description: descCtrl.text,
                        photoUrl: uploadedPhotoUrl,
                        reporterName: nameCtrl.text,
                        reporterContact: contactCtrl.text,
                        reporterDetails: detailsCtrl.text,
                      );
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      // Surface backend error feedback if report creation failed.
                      if (err != null && mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(err)));
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Submit Report'),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the Lost & Found header, status/category filters, search bar, and item cards.
  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    final q = _searchCtrl.text.trim().toLowerCase();

    // Filter reported items client-side by status chip, category dropdown, and search query.
    final items = widget.service.lostItems.where((item) {
      if (_statusFilter != 'All' && item.status != _statusFilter) return false;
      if (_categoryFilter != 'All' && item.category != _categoryFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        return item.title.toLowerCase().contains(q) ||
            item.location.toLowerCase().contains(q) ||
            (item.description ?? '').toLowerCase().contains(q) ||
            (item.reporterName ?? '').toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Board title + button to open the report creation modal.
        Row(
          children: [
            Expanded(
              child: Text('Lost & Found Board',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: textMain)),
            ),
            FilledButton.tonalIcon(
              onPressed: _openCreateModal,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Report Item'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Status filter chips (All, Found, Lost, Claimed).
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['All', 'Found', 'Lost', 'Claimed']
                .map((st) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(st, style: const TextStyle(fontSize: 11.5)),
                        selected: _statusFilter == st,
                        onSelected: (_) => setState(() => _statusFilter = st),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 8),
        // Free-text search box paired with category dropdown filter.
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  hintText: 'Search item, location, or student...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            DropdownButton<String>(
              value: _categoryFilter,
              items: _categories
                  .map((c) => DropdownMenuItem(
                      value: c,
                      child: Text(c, style: const TextStyle(fontSize: 12))))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _categoryFilter = v);
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Empty fallback when filters match no items, else render each Lost & Found card.
        if (items.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Center(
              child: Text('No lost or found reports match filters.',
                  style: TextStyle(color: textMuted)),
            ),
          )
        else
          ...items.map((item) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: item.status == 'Claimed'
                      ? AppColors.pastelMint(context)
                      : card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: item.status == 'Found'
                                ? const Color(0xFF059669).withValues(alpha: 0.14)
                                : item.status == 'Claimed'
                                    ? Colors.grey.withValues(alpha: 0.16)
                                    : const Color(0xFFD97706).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${item.status} · ${item.category}',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: textMain,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (item.photoUrl != null && item.photoUrl!.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton.icon(
                                onPressed: () => _showLostFoundPhotoDialog(
                                  context,
                                  widget.service,
                                  item,
                                ),
                                icon: const Icon(Icons.image_outlined, size: 16),
                                label: const Text('Photo',
                                    style: TextStyle(fontSize: 11.5)),
                              ),
                              IconButton(
                                tooltip: 'Download Photo',
                                onPressed: () async {
                                  final url = await widget.service
                                      .buildAuthorizedFileUrl(item.photoUrl!);
                                  if (context.mounted) {
                                    await downloadCampusFileSafely(
                                      context,
                                      widget.service.dio,
                                      url,
                                      fileName:
                                          '${item.title.replaceAll(RegExp(r'\s+'), '_')}.jpg',
                                    );
                                  }
                                },
                                icon: const Icon(Icons.download_rounded, size: 16),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(item.title,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: textMain)),
                    if (item.description != null &&
                        item.description!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(item.description!,
                            style: TextStyle(fontSize: 12, color: textMuted)),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      'Location: ${item.location} · Reported ${item.reportedDate}',
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                    if (item.reporterName != null &&
                        item.reporterName!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Student: ${item.reporterName}'
                          '${item.reporterContact != null ? ' · ${item.reporterContact}' : ''}'
                          '${item.reporterDetails != null ? ' (${item.reporterDetails})' : ''}',
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: textMain),
                        ),
                      ),
                    const SizedBox(height: 8),
                    // Toggle item status between active Found/Lost and Claimed.
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (item.status != 'Claimed')
                          FilledButton.tonal(
                            onPressed: () => widget.service
                                .markLostFoundClaimed(item.id, status: 'Claimed'),
                            child: const Text('Mark Claimed'),
                          )
                        else
                          OutlinedButton(
                            onPressed: () => widget.service
                                .markLostFoundClaimed(item.id, status: 'Found'),
                            child: const Text('Reopen'),
                          ),
                      ],
                    ),
                  ],
                ),
              )),
      ],
    );
  }
}
