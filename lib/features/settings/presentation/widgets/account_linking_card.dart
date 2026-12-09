import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';
import '../../../auth/data/services/auth_api_service.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

class AccountLinkingCard extends ConsumerStatefulWidget {
  const AccountLinkingCard({super.key});

  @override
  ConsumerState<AccountLinkingCard> createState() => _AccountLinkingCardState();
}

class _AccountLinkingCardState extends ConsumerState<AccountLinkingCard> {
  final _campusEmailController = TextEditingController();
  final _campusOtpController = TextEditingController();
  final _gmailController = TextEditingController();
  final _gmailOtpController = TextEditingController();

  bool _campusOtpSent = false;
  bool _campusBusy = false;
  bool _gmailOtpSent = false;
  bool _gmailBusy = false;
  bool _loadingAliases = false;
  String? _statusMessage;
  String? _errorMessage;
  String? _primaryEmail;
  List<Map<String, dynamic>> _linkedEmails = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadLinkedEmails);
  }

  @override
  void dispose() {
    _campusEmailController.dispose();
    _campusOtpController.dispose();
    _gmailController.dispose();
    _gmailOtpController.dispose();
    super.dispose();
  }

  Future<void> _loadLinkedEmails() async {
    final user = ref.read(authControllerProvider).valueOrNull;
    if (user == null) return;
    setState(() => _loadingAliases = true);
    try {
      final res = await ref.read(authApiServiceProvider).listLinkedEmails();
      final rawList = res['linkedEmails'];
      if (!mounted) return;
      setState(() {
        _primaryEmail = res['primaryEmail'] as String?;
        _linkedEmails = rawList is List
            ? rawList
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
            : const [];
      });
    } catch (_) {
      // Non-fatal if offline
    } finally {
      if (mounted) setState(() => _loadingAliases = false);
    }
  }

  Future<void> _requestCampusOtp() async {
    final email = _campusEmailController.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMessage = 'Enter your valid official university email.');
      return;
    }
    setState(() {
      _campusBusy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final res = await ref.read(authApiServiceProvider).requestLinkCampus(email);
      if (!mounted) return;
      if (res['alreadyLinkedToSelf'] == true) {
        setState(() => _statusMessage = res['message'] as String?);
        return;
      }
      setState(() {
        _campusOtpSent = true;
        _statusMessage = (res['message'] as String?) ??
            'Verification code sent to $email.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AuthApiService.extractErrorMessage(
          e,
          fallback: 'Failed to send verification code.',
        );
      });
    } finally {
      if (mounted) setState(() => _campusBusy = false);
    }
  }

  Future<void> _verifyCampusOtp() async {
    final email = _campusEmailController.text.trim().toLowerCase();
    final otp = _campusOtpController.text.trim();
    if (otp.length < 6) {
      setState(() => _errorMessage = 'Enter the 6-digit OTP from your university email.');
      return;
    }
    setState(() {
      _campusBusy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .verifyLinkCampus(institutionalEmail: email, otp: otp);
      if (!mounted) return;
      setState(() {
        _campusOtpSent = false;
        _campusEmailController.clear();
        _campusOtpController.clear();
        _statusMessage =
            'Campus email verified and synced! Your university workspace is active.';
      });
      await _loadLinkedEmails();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AuthApiService.extractErrorMessage(
          e,
          fallback: 'Invalid or expired verification code.',
        );
      });
    } finally {
      if (mounted) setState(() => _campusBusy = false);
    }
  }

  Future<void> _requestGmailOtp() async {
    final email = _gmailController.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMessage = 'Enter a valid Gmail address.');
      return;
    }
    setState(() {
      _gmailBusy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final res = await ref.read(authApiServiceProvider).requestAddLinkedEmail(email);
      if (!mounted) return;
      if (res['alreadyLinkedToSelf'] == true) {
        setState(() => _statusMessage = res['message'] as String?);
        return;
      }
      setState(() {
        _gmailOtpSent = true;
        _statusMessage =
            (res['message'] as String?) ?? 'Verification code sent to $email.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AuthApiService.extractErrorMessage(
          e,
          fallback: 'Failed to send verification code.',
        );
      });
    } finally {
      if (mounted) setState(() => _gmailBusy = false);
    }
  }

  Future<void> _verifyGmailOtp() async {
    final email = _gmailController.text.trim().toLowerCase();
    final otp = _gmailOtpController.text.trim();
    if (otp.length < 6) {
      setState(() => _errorMessage = 'Enter the 6-digit OTP from $email.');
      return;
    }
    setState(() {
      _gmailBusy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final res = await ref
          .read(authApiServiceProvider)
          .verifyAddLinkedEmail(email: email, otp: otp);
      if (!mounted) return;
      setState(() {
        _gmailOtpSent = false;
        _gmailController.clear();
        _gmailOtpController.clear();
        _statusMessage =
            (res['message'] as String?) ?? '$email connected to your account.';
      });
      await _loadLinkedEmails();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AuthApiService.extractErrorMessage(
          e,
          fallback: 'Invalid or expired verification code.',
        );
      });
    } finally {
      if (mounted) setState(() => _gmailBusy = false);
    }
  }

  Future<void> _removeAlias(String id) async {
    try {
      await ref.read(authApiServiceProvider).removeLinkedEmail(id);
      await _loadLinkedEmails();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AuthApiService.extractErrorMessage(
          e,
          fallback: 'Could not remove linked email.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    if (user == null) return const SizedBox.shrink();

    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    final isLinked = user.institutionalEmail != null &&
        user.institutionalEmail!.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user_rounded,
                  size: 18, color: Color(0xFF0B57D0)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Campus Identity & Multi-Gmail Sync',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: textMain,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isLinked
                      ? const Color(0xFF10B981).withValues(alpha: 0.14)
                      : const Color(0xFFF59E0B).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  user.accountType,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: isLinked
                        ? const Color(0xFF059669)
                        : const Color(0xFFD97706),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Your university email can link safely with several of your Gmail logins across Web, Mobile, and Desktop — protected by OTP to your university inbox.',
            style: TextStyle(fontSize: 12, color: textMuted),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(fontSize: 12, color: Colors.red),
              ),
            ),
          ],
          if (_statusMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0B57D0).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: const Color(0xFF0B57D0).withValues(alpha: 0.25)),
              ),
              child: Text(
                _statusMessage!,
                style: const TextStyle(
                    fontSize: 12, color: Color(0xFF0B57D0)),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (isLinked) ...[
            Text(
              'Campus Email: ${user.institutionalEmail}',
              style: TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w600, color: textMain),
            ),
            if (user.universityName != null)
              Text(
                user.universityName!,
                style: TextStyle(fontSize: 11.5, color: textMuted),
              ),
          ] else ...[
            if (!_campusOtpSent)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _campusEmailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Official University Email',
                        hintText: 'student@iiitnr.edu.in',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _campusBusy ? null : _requestCampusOtp,
                    child: Text(_campusBusy ? 'Sending...' : 'Send OTP'),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _campusOtpController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: '6-Digit Campus OTP',
                        counterText: '',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _campusBusy ? null : _verifyCampusOtp,
                    child: Text(_campusBusy ? 'Linking...' : 'Verify'),
                  ),
                ],
              ),
          ],
          const Divider(height: 22),
          Row(
            children: [
              Text(
                'Connected Sign-In Emails',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: textMain),
              ),
              const Spacer(),
              if (_loadingAliases)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Primary: ${_primaryEmail ?? user.email}',
            style: TextStyle(fontSize: 11.5, color: textMuted),
          ),
          ..._linkedEmails
              .where((e) =>
                  e['email'] != (_primaryEmail ?? user.email) &&
                  e['email'] != user.institutionalEmail)
              .map(
                (alias) => Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${alias['email']} (${alias['kind'] ?? 'GMAIL'})',
                          style: TextStyle(fontSize: 12, color: textMain),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 18, color: Colors.redAccent),
                        onPressed: () =>
                            _removeAlias(alias['id']?.toString() ?? ''),
                        tooltip: 'Remove linked Gmail',
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 10),
          if (!_gmailOtpSent)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _gmailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Connect Another Gmail',
                      hintText: 'backup@gmail.com',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _gmailBusy ? null : _requestGmailOtp,
                  child: Text(_gmailBusy ? 'Sending...' : 'Connect'),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _gmailOtpController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: '6-Digit Gmail OTP',
                      counterText: '',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _gmailBusy ? null : _verifyGmailOtp,
                  child: Text(_gmailBusy ? 'Verifying...' : 'Verify'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
