// ============================================================================
// account_linking_card.dart
// Purpose: Interactive settings card allowing students to verify an official
//   university email via OTP and link/remove additional Gmail sign-in aliases.
// Role in app: Embedded inside `MochiSettingsScreen`; reads auth state from
//   `authControllerProvider` and calls `authApiServiceProvider` endpoints.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';
import '../../../auth/data/services/auth_api_service.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

/// Settings card for verifying a campus identity and managing linked Gmail logins.
///
/// Supports two OTP-verified flows: linking an institutional `.edu` email to
/// unlock university workspace features, and connecting/removing backup Gmails.
class AccountLinkingCard extends ConsumerStatefulWidget {
  /// Creates the account linking settings card.
  const AccountLinkingCard({super.key});

  /// Creates the mutable Riverpod state managing OTP inputs and alias lists.
  @override
  ConsumerState<AccountLinkingCard> createState() => _AccountLinkingCardState();
}

/// State for `AccountLinkingCard`, handling OTP workflows and linked email CRUD.
class _AccountLinkingCardState extends ConsumerState<AccountLinkingCard> {
  // Text controllers for campus and backup Gmail addresses and their 6-digit OTPs.
  final _campusEmailController = TextEditingController();
  final _campusOtpController = TextEditingController();
  final _gmailController = TextEditingController();
  final _gmailOtpController = TextEditingController();

  // UI flow flags: active OTP step, in-flight request spinners, and feedback banners.
  bool _campusOtpSent = false;
  bool _campusBusy = false;
  bool _gmailOtpSent = false;
  bool _gmailBusy = false;
  bool _loadingAliases = false;
  String? _statusMessage;
  String? _errorMessage;
  String? _primaryEmail;
  List<Map<String, dynamic>> _linkedEmails = const [];

  /// Schedules the initial fetch of linked emails once the widget mounts.
  @override
  void initState() {
    super.initState();
    // Defer the network call until after initState completes so ref/mounted are ready.
    Future.microtask(_loadLinkedEmails);
  }

  /// Disposes all four text controllers to prevent memory leaks.
  @override
  void dispose() {
    _campusEmailController.dispose();
    _campusOtpController.dispose();
    _gmailController.dispose();
    _gmailOtpController.dispose();
    super.dispose();
  }

  /// Fetches the primary email and any linked alias emails from the auth API.
  Future<void> _loadLinkedEmails() async {
    // Skip fetching when no user session is active.
    final user = ref.read(authControllerProvider).valueOrNull;
    if (user == null) return;
    setState(() => _loadingAliases = true);
    try {
      final res = await ref.read(authApiServiceProvider).listLinkedEmails();
      final rawList = res['linkedEmails'];
      // Guard against calling setState if the user navigated away mid-request.
      if (!mounted) return;
      setState(() {
        _primaryEmail = res['primaryEmail'] as String?;
        // Normalize raw JSON maps from the API into typed String-keyed maps.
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

  /// Validates the university email input and requests a 6-digit campus OTP.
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
      // Ask backend to send OTP; handle the case where this email is already linked.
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
      // Surface server or network error message cleanly in the card banner.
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

  /// Submits the 6-digit campus OTP to verify and activate the university email.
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
      // Verify via AuthController so global user state updates across the app.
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
      // Refresh the displayed alias list after linking succeeds.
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

  /// Validates a secondary Gmail address and requests an OTP to link it.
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

  /// Verifies the 6-digit Gmail OTP and adds the address as a connected alias.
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

  /// Unlinks a previously connected Gmail alias by its server `id` and refreshes.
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

  /// Builds the account linking card, or an empty box if the user is signed out.
  @override
  Widget build(BuildContext context) {
    // Hide the entire card when there is no authenticated user.
    final user = ref.watch(authControllerProvider).valueOrNull;
    if (user == null) return const SizedBox.shrink();

    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    // A non-empty institutionalEmail means the campus identity is verified.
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
          // Card header with verification icon, title, and account-type status pill.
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
          // Inline error and status feedback banners shown after OTP or API actions.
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
          // Show verified campus details if linked; otherwise show the 2-step email -> OTP form.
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
          // Section listing primary and secondary sign-in emails with a refresh spinner.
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
          // Filter out primary and campus emails so only extra Gmail aliases show delete buttons.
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
          // Two-step form for connecting another Gmail login via OTP verification.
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
