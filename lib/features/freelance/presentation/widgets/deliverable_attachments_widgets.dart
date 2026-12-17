// ============================================================================
// deliverable_attachments_widgets.dart
// Purpose: Parses deliverable notes and structured file references into typed
// attachment items, detects hosting providers and media kinds, and renders a
// cross-platform viewer with inline image previews, audio playback, and
// expandable folder trees.
// Role in app: Used across freelance contract/order deliverable views to display
// submitted files and external links consistently on mobile and desktop.
// ============================================================================

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/external_url_helper.dart';

/// Normalized metadata for a single deliverable file or external link.
class DeliverableAttachmentItem {
  /// Creates a `DeliverableAttachmentItem` with display `name`, `url`, and optional metadata.
  const DeliverableAttachmentItem({
    required this.name,
    required this.url,
    this.relativePath,
    this.mimeType,
    this.size,
    this.kind = 'other',
    this.provider,
  });

  final String name;
  final String url;
  final String? relativePath;
  final String? mimeType;
  final int? size;
  final String kind;
  final String? provider;

  /// Serializes non-empty attachment fields to JSON for API submission.
  Map<String, dynamic> toJson() => {
    'name': name,
    'url': url,
    if (relativePath != null && relativePath!.isNotEmpty)
      'relativePath': relativePath,
    if (mimeType != null && mimeType!.isNotEmpty) 'mimeType': mimeType,
    if (size != null && size! > 0) 'size': size,
    'kind': kind,
    if (provider != null && provider!.isNotEmpty) 'provider': provider,
  };
}

/// Returns true when `host` equals `domain` or is one of its subdomains.
bool _matchesHost(String host, String domain) =>
    host == domain || host.endsWith('.$domain');

/// Infers a human-friendly service label (e.g., `Figma`, `Google Drive`) from `url`.
String detectDeliverableProvider(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return 'External Link';
  final host = uri.host.toLowerCase();
  final path = uri.path.toLowerCase();
  if (_matchesHost(host, 'drive.google.com')) {
    return path.contains('/folders/') ? 'Google Drive Folder' : 'Google Drive';
  }
  if (_matchesHost(host, 'docs.google.com')) {
    if (path.contains('/spreadsheets/')) return 'Google Sheets';
    if (path.contains('/presentation/')) return 'Google Slides';
    return 'Google Docs';
  }
  if (_matchesHost(host, 'figma.com')) return 'Figma';
  if (_matchesHost(host, 'github.com')) return 'GitHub';
  if (_matchesHost(host, 'youtube.com') || _matchesHost(host, 'youtu.be')) {
    return 'YouTube';
  }
  if (_matchesHost(host, 'loom.com')) return 'Loom Video';
  if (_matchesHost(host, 'dropbox.com')) return 'Dropbox';
  if (_matchesHost(host, 'onedrive.live.com') ||
      _matchesHost(host, 'sharepoint.com')) {
    return 'OneDrive';
  }
  if (_matchesHost(host, 'notion.so') || _matchesHost(host, 'notion.site')) {
    return 'Notion';
  }
  if (_matchesHost(host, 'canva.com')) return 'Canva';
  if (_matchesHost(host, 'res.cloudinary.com') ||
      path.contains('/api/chat/files/')) {
    return 'Uploaded File';
  }
  // Fall back to the stripped domain name for unrecognized external hosts.
  return host.replaceFirst('www.', '');
}

/// Classifies an attachment into a viewer kind (`folder`, `pdf`, `audio`,
/// `video`, `image`, `archive`, `document`, `link`, or `other`).
String classifyDeliverableKind(String name, String url, {String? mimeType}) {
  final probe = '$name $url'.toLowerCase();
  final mime = (mimeType ?? '').toLowerCase();
  if (url.toLowerCase().contains('drive.google.com') &&
      url.toLowerCase().contains('/folders/')) {
    return 'folder';
  }
  if (RegExp(r'\.pdf([?#].*)?$').hasMatch(probe) || mime == 'application/pdf') {
    return 'pdf';
  }
  if (RegExp(r'\.(mp3|wav|m4a|aac|ogg|oga|opus|flac|wma|aiff)([?#].*)?$')
          .hasMatch(probe) ||
      mime.startsWith('audio/')) {
    return 'audio';
  }
  if (RegExp(r'\.(mp4|webm|mov|m4v|mkv|avi|mpeg|3gp)([?#].*)?$')
          .hasMatch(probe) ||
      mime.startsWith('video/')) {
    return 'video';
  }
  if (RegExp(r'\.(png|jpe?g|webp|gif|svg|avif|bmp|heic)([?#].*)?$')
          .hasMatch(probe) ||
      probe.contains('/image/upload/') ||
      mime.startsWith('image/')) {
    return 'image';
  }
  if (RegExp(r'\.(zip|rar|7z|tar|gz|tgz|bz2|xz)([?#].*)?$').hasMatch(probe)) {
    return 'archive';
  }
  if (RegExp(
    r'\.(docx?|xlsx?|pptx?|csv|txt|md|rtf|odt|pages|key|epub)([?#].*)?$',
  ).hasMatch(probe)) {
    return 'document';
  }
  if (detectDeliverableProvider(url) != 'Uploaded File') return 'link';
  return 'other';
}

/// Extracts deduplicated `DeliverableAttachmentItem` entries from structured
/// `rawRefs` and inline Markdown/plain URLs in `rawNotes`, returning the
/// remaining prose `summary` alongside `items`.
({String summary, List<DeliverableAttachmentItem> items})
parseDeliverableAttachments(String? rawNotes, dynamic rawRefs) {
  final items = <DeliverableAttachmentItem>[];
  final seen = <String>{};

  // 1. Parse structured file reference objects provided by the backend.
  if (rawRefs is List) {
    for (final entry in rawRefs.whereType<Map<String, dynamic>>()) {
      final url = (entry['url'] as String?)?.trim() ?? '';
      // Skip non-HTTP(S) schemes and duplicate URLs.
      if (!url.startsWith('http://') && !url.startsWith('https://')) continue;
      if (!seen.add(url)) continue;
      final name = (entry['name'] as String?)?.trim();
      final mime = entry['mimeType'] as String?;
      final kind = (entry['kind'] as String?)?.trim();
      final rel = entry['relativePath'] as String?;
      items.add(
        DeliverableAttachmentItem(
          name: (name != null && name.isNotEmpty) ? name : 'Attached file',
          url: url,
          relativePath: rel,
          mimeType: mime,
          size: (entry['size'] as num?)?.toInt(),
          kind: (kind != null && kind.isNotEmpty && kind != 'other')
              ? kind
              : classifyDeliverableKind(name ?? '', url, mimeType: mime),
          provider:
              (entry['provider'] as String?) ?? detectDeliverableProvider(url),
        ),
      );
    }
  }

  // 2. Extract Markdown links `[label](https://...)` from free-form notes.
  final text = rawNotes ?? '';
  final mdRe = RegExp(r'\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)');
  var cleaned = text.replaceAllMapped(mdRe, (m) {
    final label = m.group(1)?.trim() ?? 'Attached file';
    final url = m.group(2)?.trim() ?? '';
    if (seen.add(url)) {
      items.add(
        DeliverableAttachmentItem(
          name: label,
          url: url,
          kind: classifyDeliverableKind(label, url),
          provider: detectDeliverableProvider(url),
        ),
      );
    }
    return '';
  });

  // 3. Extract any remaining bare HTTP(S) URLs and strip trailing punctuation.
  final urlRe = RegExp(r'https?:\/\/[^\s)]+');
  cleaned = cleaned.replaceAllMapped(urlRe, (m) {
    final url = (m.group(0) ?? '').replaceAll(RegExp(r'[.,;!?]+$'), '');
    if (seen.add(url)) {
      final provider = detectDeliverableProvider(url);
      items.add(
        DeliverableAttachmentItem(
          name: provider,
          url: url,
          kind: classifyDeliverableKind(provider, url),
          provider: provider,
        ),
      );
    }
    return '';
  });

  return (
    summary: cleaned.replaceAll(RegExp(r'\s+'), ' ').trim(),
    items: items,
  );
}

/// Rich Cross-Platform Deliverable Viewer (Images, Inline Audio Playback, PDFs,
/// Folder Trees, Video, Docs, Archives & Google Drive / Figma / GitHub / YouTube links).
class DeliverableAttachmentViewer extends StatefulWidget {
  /// Creates a deliverable attachment viewer from optional `notes` and `fileRefs`.
  const DeliverableAttachmentViewer({super.key, this.notes, this.fileRefs});

  final String? notes;
  final dynamic fileRefs;

  /// Creates the state that manages inline audio playback and attachment rendering.
  @override
  State<DeliverableAttachmentViewer> createState() =>
      _DeliverableAttachmentViewerState();
}

/// Manages inline audio playback state and renders parsed deliverable attachments.
class _DeliverableAttachmentViewerState
    extends State<DeliverableAttachmentViewer> {
  AudioPlayer? _audioPlayer;
  String? _playingUrl;

  /// Releases the audio player instance if one was lazily created.
  @override
  void dispose() {
    _audioPlayer?.dispose();
    super.dispose();
  }

  /// Toggles inline playback for an audio `url`, falling back to external open on error.
  Future<void> _toggleAudio(String url) async {
    _audioPlayer ??= AudioPlayer();
    if (_playingUrl == url) {
      await _audioPlayer!.stop();
      if (mounted) setState(() => _playingUrl = null);
      return;
    }
    try {
      await _audioPlayer!.stop();
      await _audioPlayer!.play(UrlSource(url));
      if (mounted) setState(() => _playingUrl = url);
      _audioPlayer!.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _playingUrl = null);
      });
    } catch (_) {
      // Fall back to launching the URL externally if inline playback fails.
      await _openExternal(url);
    }
  }

  /// Opens `url` using the app's safe external URL launcher helper.
  Future<void> _openExternal(String url) async {
    await openExternalUrlSafely(context, url);
  }

  /// Maps a normalized attachment `kind` to its representative Material icon.
  IconData _iconForKind(String kind) {
    switch (kind) {
      case 'image':
        return Icons.image_outlined;
      case 'video':
        return Icons.videocam_outlined;
      case 'audio':
        return Icons.audiotrack_rounded;
      case 'pdf':
        return Icons.picture_as_pdf_outlined;
      case 'document':
        return Icons.description_outlined;
      case 'archive':
        return Icons.folder_zip_outlined;
      case 'folder':
        return Icons.folder_open_rounded;
      case 'link':
        return Icons.add_to_drive_rounded;
      default:
        return Icons.insert_drive_file_outlined;
    }
  }

  /// Maps a normalized attachment `kind` to its accent badge color.
  Color _colorForKind(String kind) {
    switch (kind) {
      case 'image':
        return const Color(0xFF0EA5E9);
      case 'video':
        return const Color(0xFF8B5CF6);
      case 'audio':
        return const Color(0xFFEC4899);
      case 'pdf':
        return const Color(0xFFEF4444);
      case 'document':
        return const Color(0xFF10B981);
      case 'archive':
      case 'folder':
        return const Color(0xFFF59E0B);
      case 'link':
        return const Color(0xFF3B82F6);
      default:
        return const Color(0xFF64748B);
    }
  }

  /// Builds the cleaned summary text, standalone attachment cards, and folder trees.
  @override
  Widget build(BuildContext context) {
    final parsed = parseDeliverableAttachments(widget.notes, widget.fileRefs);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    final border = AppColors.cardBorder(context);
    final card = AppColors.card(context);

    // Partition attachments into root folder groups (by relativePath) vs standalone cards.
    final folderGroups = <String, List<DeliverableAttachmentItem>>{};
    final standalone = <DeliverableAttachmentItem>[];
    for (final item in parsed.items) {
      if (item.relativePath != null && item.relativePath!.contains('/')) {
        final root = item.relativePath!.split('/').first;
        folderGroups.putIfAbsent(root, () => []).add(item);
      } else {
        standalone.add(item);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Cleaned deliverable notes prose (with raw attachment URLs removed).
        if (parsed.summary.isNotEmpty)
          Text(
            parsed.summary,
            style: TextStyle(fontSize: 12.5, color: textMain, height: 1.4),
          ),
        // Standalone file and link cards (with inline preview for images and play/stop for audio).
        if (standalone.isNotEmpty) ...[
          const SizedBox(height: 8),
          ...standalone.map((item) {
            final tint = _colorForKind(item.kind);
            final isPlaying = _playingUrl == item.url;
            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.kind == 'image')
                    InkWell(
                      onTap: () => _openExternal(item.url),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(13),
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(13),
                        ),
                        child: Image.network(
                          item.url,
                          height: 140,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  InkWell(
                    onTap: () => item.kind == 'audio'
                        ? _toggleAudio(item.url)
                        : _openExternal(item.url),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: tint.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              item.kind == 'audio'
                                  ? (isPlaying
                                        ? Icons.stop_rounded
                                        : Icons.play_arrow_rounded)
                                  : _iconForKind(item.kind),
                              size: 18,
                              color: tint,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: textMain,
                                  ),
                                ),
                                // Warn visually if the URL is a known placeholder sample link.
                                Text(
                                  isPlaceholderExternalUrl(item.url)
                                      ? '${item.provider ?? item.kind.toUpperCase()} · Sample placeholder link'
                                      : '${item.provider ?? item.kind.toUpperCase()}${item.kind == 'audio' ? (isPlaying ? ' · Playing' : ' · Tap to play') : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: isPlaceholderExternalUrl(item.url)
                                        ? const Color(0xFFD97706)
                                        : textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.open_in_new_rounded,
                            size: 16,
                            color: textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
        // Expandable folder groups for multi-file directory uploads.
        if (folderGroups.isNotEmpty) ...[
          const SizedBox(height: 6),
          ...folderGroups.entries.map((entry) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                ),
              ),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                leading: const Icon(
                  Icons.folder_open_rounded,
                  color: Color(0xFFF59E0B),
                  size: 20,
                ),
                title: Text(
                  '${entry.key}/ (${entry.value.length} files)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: textMain,
                  ),
                ),
                children: entry.value.map((f) {
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      _iconForKind(f.kind),
                      size: 18,
                      color: _colorForKind(f.kind),
                    ),
                    title: Text(
                      f.relativePath ?? f.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: textMain),
                    ),
                    trailing: Icon(
                      Icons.open_in_new_rounded,
                      size: 15,
                      color: textMuted,
                    ),
                    onTap: () => _openExternal(f.url),
                  );
                }).toList(),
              ),
            );
          }),
        ],
      ],
    );
  }
}
