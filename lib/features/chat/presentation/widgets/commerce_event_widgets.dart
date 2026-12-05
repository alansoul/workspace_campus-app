import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/chat_models.dart';
import '../../data/services/chat_service.dart';

String resolveCircleAssetUrl(String? raw) {
  final clean = (raw ?? '').trim();
  if (clean.isEmpty) return '';
  if (clean.startsWith('http://') ||
      clean.startsWith('https://') ||
      clean.startsWith('data:')) {
    return clean;
  }
  final base = ApiEndpoints.baseUrl.replaceAll(RegExp(r'/api/?$'), '');
  if (clean.startsWith('/')) return '$base$clean';
  return '$base/$clean';
}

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

final Map<String, Uint8List> _dataUriAvatarCache = <String, Uint8List>{};

Uint8List? _decodeDataUriImage(String dataUri) {
  final cached = _dataUriAvatarCache[dataUri];
  if (cached != null) return cached;
  final comma = dataUri.indexOf(',');
  if (comma < 0) return null;
  try {
    final decoded = base64Decode(dataUri.substring(comma + 1));
    if (decoded.isEmpty) return null;
    if (_dataUriAvatarCache.length > 100) {
      _dataUriAvatarCache.clear();
    }
    _dataUriAvatarCache[dataUri] = decoded;
    return decoded;
  } catch (_) {
    return null;
  }
}

class CircleAvatarWidget extends StatelessWidget {
  final String? avatarUrl;
  final String name;
  final double size;
  final Map<String, String>? authHeaders;

  const CircleAvatarWidget({
    super.key,
    this.avatarUrl,
    required this.name,
    this.size = 34,
    this.authHeaders,
  });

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

  @override
  Widget build(BuildContext context) {
    final resolved = resolveCircleAssetUrl(avatarUrl);
    final initials = _initials();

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

class FlutterPaymentRequestCard extends StatefulWidget {
  final ChatService chat;
  final ChatPaymentRequestModel payment;
  final bool isMe;

  const FlutterPaymentRequestCard({
    super.key,
    required this.chat,
    required this.payment,
    required this.isMe,
  });

  @override
  State<FlutterPaymentRequestCard> createState() =>
      _FlutterPaymentRequestCardState();
}

class _FlutterPaymentRequestCardState extends State<FlutterPaymentRequestCard> {
  final TextEditingController _utrCtrl = TextEditingController();
  bool _showQr = false;

  @override
  void dispose() {
    _utrCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    final chat = widget.chat;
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
                if (isPending || isVerifying) ...[
                  const SizedBox(height: 10),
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
                            if (utr.length < 8) return;
                            await chat.submitPaymentUtr(payment.id, utr);
                            _utrCtrl.clear();
                          },
                          child: const Text('Submit UTR'),
                        ),
                      ],
                    ),
                  ],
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

class FlutterEventCardWidget extends StatelessWidget {
  final ChatService chat;
  final ChatEventCardModel event;

  const FlutterEventCardWidget({
    super.key,
    required this.chat,
    required this.event,
  });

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
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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

Future<void> showPaymentRequestDialog({
  required BuildContext context,
  required ChatService chat,
}) async {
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
            if (upi.isEmpty || payee.isEmpty || rupees < 1) return;
            await chat.createPaymentRequest(
              upiId: upi,
              payeeName: payee,
              amountPaise: (rupees * 100).round(),
              note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
              escrowContractId: escrowCtrl.text.trim().isEmpty
                  ? null
                  : escrowCtrl.text.trim(),
            );
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          child: const Text('Send'),
        ),
      ],
    ),
  );

  upiCtrl.dispose();
  payeeCtrl.dispose();
  amountCtrl.dispose();
  noteCtrl.dispose();
  escrowCtrl.dispose();
}

Future<void> showCreateEventDialog({
  required BuildContext context,
  required ChatService chat,
}) async {
  final titleCtrl = TextEditingController();
  final locCtrl = TextEditingController();
  final descCtrl = TextEditingController();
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
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          child: const Text('Post Event'),
        ),
      ],
    ),
  );

  titleCtrl.dispose();
  locCtrl.dispose();
  descCtrl.dispose();
}
