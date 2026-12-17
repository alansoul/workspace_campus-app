// ============================================================================
// otp_code_boxes.dart
// Purpose: Six-digit OTP input (`OtpCodeBoxes`) with auto-advance, paste/SMS
//          autofill, and clipboard fallback, plus cooldown resend (`OtpResendBar`).
// Role in app: Reused across OTP verification, `ForgotPasswordFlow`, and
//              `UniversityOnboardingSheet` wherever a 6-digit code is entered.
// ============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/constants/app_colors.dart';

/// Custom 6-digit fluid OTP verification boxes supporting paste, auto-advance,
/// OS-level SMS/email autofill (Android & iOS), and clipboard polling fallback.
class OtpCodeBoxes extends StatefulWidget {
  /// Current OTP string held by the parent widget (0 to 6 digits).
  final String value;

  /// Called whenever any digit changes or a full code is pasted/autofilled.
  final ValueChanged<String> onChanged;

  /// Optional callback fired once all 6 digits are filled.
  final VoidCallback? onCompleted;

  /// Whether the digit fields and paste button accept input.
  final bool enabled;

  /// Creates an `OtpCodeBoxes` widget.
  const OtpCodeBoxes({
    super.key,
    required this.value,
    required this.onChanged,
    this.onCompleted,
    this.enabled = true,
  });

  /// Creates the state managing controllers, focus nodes, and clipboard checks.
  @override
  State<OtpCodeBoxes> createState() => _OtpCodeBoxesState();
}

/// State for `OtpCodeBoxes` coordinating 6 individual digit fields, focus
/// traversal, app-resume lifecycle listening, and clipboard OTP extraction.
class _OtpCodeBoxesState extends State<OtpCodeBoxes>
    with WidgetsBindingObserver {
  /// Fixed number of OTP digit boxes.
  static const int _length = 6;

  /// One controller per digit box so each box shows a single character.
  late final List<TextEditingController> _controllers;

  /// One focus node per digit box to support automatic forward/back focus jumps.
  late final List<FocusNode> _focusNodes;

  /// Delayed one-shot timer for checking the clipboard right after mount.
  Timer? _clipboardDelayTimer;

  /// Initializes controllers, focus nodes, lifecycle observer, and clipboard checks.
  @override
  void initState() {
    super.initState();
    // Observe app lifecycle so returning from SMS/email triggers a clipboard check.
    WidgetsBinding.instance.addObserver(this);
    _controllers = List.generate(_length, (_) => TextEditingController());
    _focusNodes = List.generate(_length, (_) => FocusNode());
    _syncFromExternalValue(widget.value);

    // Clipboard polling: check on mount (delayed) and when first box is focused
    _clipboardDelayTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _checkClipboardForOtp();
    });
    _focusNodes[0].addListener(() {
      if (_focusNodes[0].hasFocus) _checkClipboardForOtp();
    });
  }

  /// Checks the clipboard when the user switches back from another app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // User returned from mail/SMS app — check clipboard for copied OTP
      _checkClipboardForOtp();
    }
  }

  /// Populates all 6 boxes from a validated external `code` and fires callbacks.
  void _applyExternalOtp(String code) {
    if (!mounted || !widget.enabled) return;
    // Ignore invalid codes or values already displayed in the boxes.
    if (!RegExp(r'^\d{6}$').hasMatch(code) || code == _combinedCode()) return;
    _syncFromExternalValue(code);
    widget.onChanged(code);
    // Dismiss keyboard focus once all 6 digits are filled.
    _focusNodes.last.unfocus();
    widget.onCompleted?.call();
    setState(() {});
  }

  /// Extracts a 6-digit OTP when the clipboard holds a pure 6-digit code
  /// or a recognizable Northstar verification code snippet.
  static String? _extractOtpFromText(String raw) {
    final trimmed = raw.trim();
    // Fast path: clipboard contains only the 6-digit code.
    if (RegExp(r'^\d{6}$').hasMatch(trimmed)) {
      return trimmed;
    }
    // Fallback: extract a 6-digit token only when OTP-related keywords appear,
    // avoiding accidental autofill of unrelated 6-digit numbers.
    if (RegExp(r'verification code|northstar|\botp\b', caseSensitive: false)
        .hasMatch(trimmed)) {
      final match = RegExp(r'\b(\d{6})\b').firstMatch(trimmed);
      return match?.group(1);
    }
    return null;
  }

  /// Polls the clipboard for a 6-digit OTP string and auto-fills if found.
  /// Clears the clipboard after use to prevent repeated fills.
  Future<void> _checkClipboardForOtp() async {
    if (!mounted || !widget.enabled) return;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final extracted = _extractOtpFromText(data?.text ?? '');
      if (extracted != null && extracted != _combinedCode()) {
        _applyExternalOtp(extracted);
        // Clear clipboard to prevent autofilling stale codes on re-open
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    } catch (_) {
      // Clipboard access can be restricted on some platforms — ignore silently
    }
  }

  /// Syncs box contents if the parent resets or updates `value` externally.
  @override
  void didUpdateWidget(covariant OtpCodeBoxes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && widget.value != _combinedCode()) {
      _syncFromExternalValue(widget.value);
    }
  }

  /// Distributes numeric characters from `code` across the 6 controllers.
  void _syncFromExternalValue(String code) {
    final digits = code.replaceAll(RegExp(r'\D'), '');
    for (var i = 0; i < _length; i++) {
      final char = i < digits.length ? digits[i] : '';
      // Avoid rewriting unchanged controllers to preserve cursor stability.
      if (_controllers[i].text != char) {
        _controllers[i].text = char;
      }
    }
  }

  /// Concatenates the current characters from all 6 digit boxes.
  String _combinedCode() => _controllers.map((c) => c.text).join();

  /// Cancels pending timers, unregisters lifecycle observer, and disposes fields.
  @override
  void dispose() {
    _clipboardDelayTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  /// Handles single-digit entry, backspace navigation, and multi-digit paste
  /// inside box `index`.
  void _handleDigitChange(int index, String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');

    // Handle multi-digit paste from clipboard / SMS autofill
    if (digits.length > 1) {
      for (var i = 0; i < _length; i++) {
        _controllers[i].text = i < digits.length ? digits[i] : '';
      }
      final combined = _combinedCode();
      widget.onChanged(combined);
      if (combined.length == _length) {
        _focusNodes.last.unfocus();
        widget.onCompleted?.call();
      } else {
        // Focus the next unfilled box if fewer than 6 digits were pasted.
        final nextIdx = digits.length.clamp(0, _length - 1);
        _focusNodes[nextIdx].requestFocus();
      }
      setState(() {});
      return;
    }

    // Keep only the single digit and place the caret at the end.
    _controllers[index].text = digits;
    _controllers[index].selection =
        TextSelection.collapsed(offset: digits.length);

    // Advance focus on digit entry, or step back when cleared.
    if (digits.isNotEmpty && index < _length - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (digits.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }

    final combined = _combinedCode();
    widget.onChanged(combined);
    if (combined.length == _length) {
      widget.onCompleted?.call();
    }
    setState(() {});
  }

  /// Builds the row of 6 animated OTP boxes and a manual clipboard-paste button.
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Group fields in `AutofillGroup` so Android/iOS one-time code suggestions
        // can fill the entire sequence smoothly.
        AutofillGroup(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(_length, (index) {
              final hasDigit = _controllers[index].text.isNotEmpty;
              final isFocused = _focusNodes[index].hasFocus;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: index == 0 || index == 5 ? 2 : 4,
                  ),
                  // Highlight the active or filled box with border, fill, and glow.
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 54,
                    decoration: BoxDecoration(
                      color: hasDigit
                          ? AppColors.primaryContainer
                          : Colors.white.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isFocused
                            ? AppColors.primary
                            : (hasDigit
                                ? AppColors.primary.withValues(alpha: 0.45)
                                : AppColors.border),
                        width: isFocused ? 1.8 : 1.2,
                      ),
                      boxShadow: isFocused
                          ? [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.14),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: TextField(
                        controller: _controllers[index],
                        focusNode: _focusNodes[index],
                        enabled: widget.enabled,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        // OS-level autofill hints: Android SMS chip + iOS QuickType bar
                        autofillHints: const [AutofillHints.oneTimeCode],
                        enableSuggestions: false,
                        autocorrect: false,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          counterText: '',
                          contentPadding: EdgeInsets.zero,
                        ),
                        onTap: () {
                          // Refresh focus styling and try reading a copied OTP on tap.
                          setState(() {});
                          _checkClipboardForOtp();
                        },
                        onChanged: (val) => _handleDigitChange(index, val),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 10),
        // Explicit fallback button for platforms/browsers that block auto-polling.
        Align(
          alignment: Alignment.center,
          child: TextButton.icon(
            onPressed: widget.enabled ? _checkClipboardForOtp : null,
            icon: const Icon(Icons.content_paste_rounded, size: 14),
            label: const Text('Paste code from clipboard'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              backgroundColor: AppColors.primaryContainer.withValues(alpha: 0.65),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Resend OTP action link with a fixed, non-shifting tabular countdown timer.
class OtpResendBar extends StatefulWidget {
  /// Async callback executed when the user taps "Request again".
  final Future<void> Function() onResend;

  /// Disables the resend action while a parent auth request is running.
  final bool isLoading;

  /// Creates an `OtpResendBar`.
  const OtpResendBar({
    super.key,
    required this.onResend,
    this.isLoading = false,
  });

  /// Creates the state managing the 30-second resend cooldown timer.
  @override
  State<OtpResendBar> createState() => _OtpResendBarState();
}

/// State for `OtpResendBar` that ticks down a 30-second cooldown before
/// enabling the resend button.
class _OtpResendBarState extends State<OtpResendBar> {
  /// Remaining seconds before the user can request a new OTP.
  int _secondsLeft = 30;

  /// Periodic 1-second timer driving the countdown display.
  Timer? _timer;

  /// Starts the initial 30-second cooldown as soon as the bar appears.
  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  /// Resets the countdown to 30 seconds and starts a periodic 1-second timer.
  void _startCooldown() {
    _timer?.cancel();
    setState(() => _secondsLeft = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        // Stop the timer cleanly once the countdown reaches zero.
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft -= 1);
      }
    });
  }

  /// Cancels any active countdown timer when the widget is removed.
  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Builds the prompt text and the countdown/resend `TextButton`.
  @override
  Widget build(BuildContext context) {
    final canResend = _secondsLeft == 0 && !widget.isLoading;
    // Zero-pad seconds (`09s`) so the width remains stable while ticking down.
    final secondsText = _secondsLeft.toString().padLeft(2, '0');
    return SizedBox(
      width: double.infinity,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Flexible(
            child: Text(
              "Didn't receive the code?",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: canResend
                ? () async {
                    await widget.onResend();
                    // Restart cooldown after the resend request finishes.
                    if (mounted) _startCooldown();
                  }
                : null,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              _secondsLeft > 0
                  ? 'Request again in ${secondsText}s'
                  : 'Request again',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                // Tabular figures keep digit widths equal so the text doesn't jitter.
                fontFeatures: const [FontFeature.tabularFigures()],
                color: canResend ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
