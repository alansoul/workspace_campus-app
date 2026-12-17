// ============================================================================
// commerce_event_widgets.dart
// Purpose: Shared Circle chat avatars, wallpaper themes, UPI payment request
//   cards, campus event cards, and their creation dialogs.
// Role in app: Presentation widgets in the chat feature that connect to
//   `ChatService` and `chat_models.dart` to render interactive commerce/event
//   bubbles and modal creation dialogs across Circle conversations.
// ============================================================================

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';

/// Resolves a raw Circle asset path or URL into a usable network or `data:` URI.
///
/// Relative paths are prefixed with the server root derived from
/// `ApiEndpoints.baseUrl` (with any trailing `/api` segment stripped). Returns
/// an empty string if `raw` is `null` or blank.
String resolveCircleAssetUrl(String? raw) {
  final clean = (raw ?? '').trim();
  if (clean.isEmpty) return '';
  // Leave fully-qualified URLs and inline base64 data URIs unchanged.
  if (clean.startsWith('http://') ||
      clean.startsWith('https://') ||
      clean.startsWith('data:')) {
    return clean;
  }
  // Strip trailing `/api` so static/uploaded asset paths resolve against host root.
  final base = ApiEndpoints.baseUrl.replaceAll(RegExp(r'/api/?$'), '');
  if (clean.startsWith('/')) return '$base$clean';
  return '$base/$clean';
}

/// Returns the chat conversation background `Color` for a given `themeId`.
///
/// Adapts each preset (`midnight`, `emerald`, `indigo`, `sunset`) to the
/// current `Brightness` and falls back to `AppColors.bg` for unknown themes.
Color chatWallpaperBackground(BuildContext context, String themeId) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  switch (themeId) {
    case 'midnight':
      return isDark ? const Color(0xFF0B1120) : const Color(0xFFE8EEF7);
    case 'emerald':
      return isDark ? const Color(0xFF071C17) : const Color(0xFFE7F6F0);
    case 'indigo':
      return isDark ? const Color(0xFF10132B) : const Color(0xFFEEF0FF);
    case 'sunset':
      return isDark ? const Color(0xFF1E1311) : const Color(0xFFFFF3EC);
    default:
      return AppColors.bg(context);
  }
}

// In-memory cache of decoded `data:` URI avatar bytes to avoid repeated base64 decoding on rebuilds.
final Map<String, Uint8List> _dataUriAvatarCache = <String, Uint8List>{};

/// Decodes a base64 `data:` image URI into raw bytes, caching up to 100 entries.
///
/// Returns `null` if the URI has no comma delimiter, decodes to empty bytes,
/// or contains invalid base64 data so callers can safely show a fallback avatar.
Uint8List? _decodeDataUriImage(String dataUri) {
  final cached = _dataUriAvatarCache[dataUri];
  if (cached != null) return cached;
  // Data URIs store metadata before the first comma and base64 payload after it.
  final comma = dataUri.indexOf(',');
  if (comma < 0) return null;
  try {
    final decoded = base64Decode(dataUri.substring(comma + 1));
    if (decoded.isEmpty) return null;
    // Clear the cache once it exceeds 100 avatars to keep memory usage bounded.
    if (_dataUriAvatarCache.length > 100) {
      _dataUriAvatarCache.clear();
    }
    _dataUriAvatarCache[dataUri] = decoded;
    return decoded;
  } catch (_) {
    // Malformed base64 payloads fall back to the initials badge.
    return null;
  }
}

/// Circular avatar widget for Circle users and rooms with initials fallback.
///
/// Supports HTTP/HTTPS URLs (with optional `authHeaders`), inline `data:` image
/// URIs, and an emerald initials badge when no image is available or loading fails.
class CircleAvatarWidget extends StatelessWidget {
  /// Raw avatar image path, URL, or `data:` URI.
  final String? avatarUrl;

  /// Display name used to derive fallback initials.
  final String name;

  /// Diameter of the circular avatar in logical pixels.
  final double size;

  /// Optional HTTP headers (such as auth tokens) passed to `Image.network`.
  final Map<String, String>? authHeaders;

  /// Creates a circular avatar with optional image URL and initials fallback.
  const CircleAvatarWidget({
    super.key,
    this.avatarUrl,
    required this.name,
    this.size = 34,
    this.authHeaders,
  });

  /// Extracts 1–2 uppercase initials from `name`, defaulting to `'U'` if empty.
  String _initials() {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  /// Builds either a decoded memory image, network image, or initials badge.
  @override
  Widget build(BuildContext context) {
    final resolved = resolveCircleAssetUrl(avatarUrl);
    final initials = _initials();

    // Shared fallback badge displayed when no valid image can be rendered.
    Widget fallback() => Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.accentEmerald,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    if (resolved.isEmpty) {
      return fallback();
    }

    // Handle inline base64 images via in-memory decoding.
    if (resolved.startsWith('data:')) {
      final bytes = _decodeDataUriImage(resolved);
      if (bytes == null) return fallback();
      return ClipOval(
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback(),
        ),
      );
    }

    // Otherwise load from the network with optional auth headers and error fallback.
    return ClipOval(
      child: Image.network(
        resolved,
        width: size,
        height: size,
        fit: BoxFit.cover,
        headers: authHeaders,
        errorBuilder: (_, _, _) => fallback(),
      ),
    );
  }
}

/// Interactive UPI payment request card rendered inside a chat bubble.
///
/// Displays amount, payee details, status badge, expandable UPI QR code,
/// payer UTR submission controls, and requester confirmation/cancellation tools.
class FlutterPaymentRequestCard extends StatefulWidget {
  /// Active `ChatService` instance handling payment verification and updates.
  final ChatService chat;

  /// Payment request model containing status, UPI URI, amount, and metadata.
  final ChatPaymentRequestModel payment;

  /// Whether this chat bubble was sent by the current user.
  final bool isMe;

  /// Creates an interactive UPI payment request card.
  const FlutterPaymentRequestCard({
    super.key,
    required this.chat,
    required this.payment,
    required this.isMe,
  });

  /// Creates mutable state for the UTR field and QR code toggle.
  @override
  State<FlutterPaymentRequestCard> createState() =>
      _FlutterPaymentRequestCardState();
}

/// State for `FlutterPaymentRequestCard` tracking UTR text input and QR display.
class _FlutterPaymentRequestCardState extends State<FlutterPaymentRequestCard> {
  // Controller for the payer's 12-digit UPI transaction reference (UTR) input.
  final TextEditingController _utrCtrl = TextEditingController();
  // Toggles inline UPI QR code visibility on the card.
  bool _showQr = false;

  /// Disposes the UTR text controller when the card is removed from the tree.
  @override
  void dispose() {
    _utrCtrl.dispose();
    super.dispose();
  }

  /// Builds the payment header, details, optional badges/QR, and role-based actions.
  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    final chat = widget.chat;
    // Derive lifecycle flags and whether the signed-in user created this request.
    final isPending = payment.status == 'PENDING';
    final isVerifying = payment.status == 'VERIFICATION_PENDING';
    final isPaid = payment.status == 'PAID';
    final isRequester = chat.circleMe?.userId == payment.requesterId;

    return Container(
      width: 268,
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.accentEmerald.withValues(alpha: 0.4),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header banner with payment label and status pill.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: AppColors.accentEmerald,
            child: Row(
              children: [
                const Icon(
                  Icons.currency_rupee_rounded,
                  size: 16,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                const Expanded(
                  child: Text(
                    'UPI / Verified Payment',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isPaid
                        ? Colors.green.shade200
                        : isVerifying
                        ? Colors.amber.shade200
                        : Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isVerifying ? 'VERIFYING' : payment.status,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: isPaid
                          ? Colors.green.shade900
                          : isVerifying
                          ? Colors.amber.shade900
                          : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Main card body: amount, payee info, optional metadata, QR code, and actions.
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '₹${payment.amountRupees}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textMain(context),
                  ),
                ),
                Text(
                  payment.payeeName,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMain(context),
                  ),
                ),
                const SizedBox(height: 2),
                // UPI address row with one-tap clipboard copy.
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        payment.upiId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: payment.upiId));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('UPI ID copied')),
                        );
                      },
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          'Copy',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accentEmerald,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                // Optional note, escrow contract tag, and submitted UTR badge.
                if (payment.note != null && payment.note!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    payment.note!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ],
                if (payment.escrowContractId != null &&
                    payment.escrowContractId!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.indigo.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Escrow Ref: ${payment.escrowContractId}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.indigo,
                      ),
                    ),
                  ),
                ],
                if (payment.utrNumber != null &&
                    payment.utrNumber!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'UTR: ${payment.utrNumber}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                // Expandable UPI QR code rendered on a white card for reliable scanning.
                if (_showQr) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: QrImageView(
                        data: payment.upiUri,
                        version: QrVersions.auto,
                        size: 148,
                      ),
                    ),
                  ),
                ],
                // Interactive payment and verification controls shown while unpaid.
                if (isPending || isVerifying) ...[
                  const SizedBox(height: 10),
                  // Primary row: open installed UPI app or toggle the inline QR code.
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.accentEmerald,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            textStyle: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () async {
                            final uri = Uri.tryParse(payment.upiUri);
                            if (uri != null) {
                              await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          },
                          child: const Text('Pay via UPI'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => setState(() => _showQr = !_showQr),
                        child: Text(_showQr ? 'Hide QR' : 'Scan QR'),
                      ),
                    ],
                  ),
                  // Payers enter their UTR number after paying so the requester can verify.
                  if (!isRequester) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _utrCtrl,
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: '12-digit UPI UTR',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 7,
                              ),
                              border: OutlineInputBorder(),
                            ),
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () async {
                            final utr = _utrCtrl.text.trim();
                            // Ignore obviously incomplete UTR references before calling the API.
                            if (utr.length < 8) return;
                            await chat.submitPaymentUtr(payment.id, utr);
                            _utrCtrl.clear();
                          },
                          child: const Text('Submit UTR'),
                        ),
                      ],
                    ),
                  ],
                  // Requesters can confirm receipt, reject a submitted UTR, or cancel.
                  if (isRequester) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.accentEmerald,
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              textStyle: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () => chat.markPaymentPaid(payment.id),
                            child: const Text('Confirm Received'),
                          ),
                        ),
                        if (isVerifying) ...[
                          const SizedBox(width: 6),
                          OutlinedButton(
                            onPressed: () => chat.rejectPaymentUtr(payment.id),
                            child: const Text(
                              'Reject',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => chat.cancelPaymentRequest(payment.id),
                        child: const Text(
                          'Cancel Request',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact campus event card embedded inside chat messages with live RSVP pills.
class FlutterEventCardWidget extends StatelessWidget {
  /// Active `ChatService` used to submit event RSVP responses.
  final ChatService chat;

  /// Event metadata and live RSVP counts to display.
  final ChatEventCardModel event;

  /// Creates an event card widget for the given `event`.
  const FlutterEventCardWidget({
    super.key,
    required this.chat,
    required this.event,
  });

  /// Builds the date badge, event details, and three-state RSVP action row.
  @override
  Widget build(BuildContext context) {
    final months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    // Clamp month index (1–12 -> 0–11) and format `DD MMM · HH:MM` timestamp.
    final mLabel = months[(event.startsAt.month - 1).clamp(0, 11)];
    final timeStr =
        '${event.startsAt.day} $mLabel · ${event.startsAt.hour.toString().padLeft(2, '0')}:${event.startsAt.minute.toString().padLeft(2, '0')}';

    return Container(
      width: 268,
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top section: calendar date tile paired with event title, time, and venue.
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Square indigo date badge showing month and day.
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.indigo,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        mLabel,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${event.startsAt.day}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CAMPUS EVENT',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.indigo,
                        ),
                      ),
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMain(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        timeStr,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                      if (event.location != null &&
                          event.location!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          '📍 ${event.location}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Bottom RSVP bar with live attendee counts per response state.
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                _rsvpBtn(context, 'GOING', 'Going (${event.goingCount})'),
                const SizedBox(width: 4),
                _rsvpBtn(context, 'MAYBE', 'Maybe (${event.maybeCount})'),
                const SizedBox(width: 4),
                _rsvpBtn(context, 'DECLINED', 'No (${event.declinedCount})'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Builds an individual RSVP option pill, highlighted when matching `event.myResponse`.
  Widget _rsvpBtn(BuildContext context, String value, String label) {
    final active = event.myResponse == value;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => chat.rsvpChatEvent(event.id, value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.accentEmerald : AppColors.bg(context),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active
                  ? AppColors.accentEmerald
                  : AppColors.cardBorder(context),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : AppColors.textMain(context),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a modal dialog for creating and posting a UPI payment request in chat.
///
/// Pre-fills the payee name from `chat.circleMe` when available, converts the
/// entered INR rupee amount to paise, and cleans up all controllers on close.
Future<void> showPaymentRequestDialog({
  required BuildContext context,
  required ChatService chat,
}) async {
  // Pre-populate payee name and default amount for quick peer requests.
  final upiCtrl = TextEditingController();
  final payeeCtrl = TextEditingController(
    text: chat.circleMe?.fullName ?? 'Campus Peer',
  );
  final amountCtrl = TextEditingController(text: '250');
  final noteCtrl = TextEditingController();
  final escrowCtrl = TextEditingController();

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Request UPI Payment',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: upiCtrl,
              decoration: const InputDecoration(
                labelText: 'UPI ID (e.g. name@okaxis)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: payeeCtrl,
              decoration: const InputDecoration(labelText: 'Payee Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount (₹ INR)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: escrowCtrl,
              decoration: const InputDecoration(
                labelText: 'Escrow Ref (optional)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final upi = upiCtrl.text.trim();
            final payee = payeeCtrl.text.trim();
            final rupees = double.tryParse(amountCtrl.text.trim()) ?? 0;
            // Require valid UPI ID, payee name, and at least ₹1 before submitting.
            if (upi.isEmpty || payee.isEmpty || rupees < 1) return;
            await chat.createPaymentRequest(
              upiId: upi,
              payeeName: payee,
              // Backend expects integer paise (1 INR = 100 paise).
              amountPaise: (rupees * 100).round(),
              note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
              escrowContractId: escrowCtrl.text.trim().isEmpty
                  ? null
                  : escrowCtrl.text.trim(),
            );
            // Guard navigation with `ctx.mounted` in case dialog was dismissed mid-request.
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          child: const Text('Send'),
        ),
      ],
    ),
  );

  // Dispose form controllers after the dialog route completes.
  upiCtrl.dispose();
  payeeCtrl.dispose();
  amountCtrl.dispose();
  noteCtrl.dispose();
  escrowCtrl.dispose();
}

/// Shows a modal dialog to create and post a campus event card in the active chat.
///
/// Defaults the start time to two hours from now and disposes form controllers
/// once the dialog is dismissed.
Future<void> showCreateEventDialog({
  required BuildContext context,
  required ChatService chat,
}) async {
  final titleCtrl = TextEditingController();
  final locCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  // Default event start time to 2 hours ahead of creation.
  DateTime startsAt = DateTime.now().add(const Duration(hours: 2));

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Create Event Card',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Event Title'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: locCtrl,
              decoration: const InputDecoration(
                labelText: 'Location (optional)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: 'Details (optional)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final title = titleCtrl.text.trim();
            // Do not post an event without a title.
            if (title.isEmpty) return;
            await chat.createChatEvent(
              title: title,
              startsAt: startsAt,
              location: locCtrl.text.trim().isEmpty
                  ? null
                  : locCtrl.text.trim(),
              description: descCtrl.text.trim().isEmpty
                  ? null
                  : descCtrl.text.trim(),
            );
            // Only pop if the dialog context is still mounted after awaiting the API.
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          child: const Text('Post Event'),
        ),
      ],
    ),
  );

  // Clean up dialog input controllers after dismissal.
  titleCtrl.dispose();
  locCtrl.dispose();
  descCtrl.dispose();
}
