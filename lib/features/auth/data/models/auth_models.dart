// ============================================================================
// auth_models.dart
// Purpose: Data models, enums, and domain/password validation helpers for
//          authentication, OTP verification, and university onboarding.
// Role in app: Shared across `AuthApiService`, `AuthRepository`,
//              `AuthFlowController`, and the auth UI widgets.
// ============================================================================

import 'user_model.dart';

/// Supported OTP request purposes matching `RequestOtpDto` in campus-api.
enum OtpPurpose {
  /// Existing user signing in via a one-time email code.
  login('LOGIN'),

  /// New user verifying their email during registration.
  register('REGISTER'),

  /// User verifying email ownership to reset a forgotten password.
  resetPassword('RESET_PASSWORD');

  /// Exact enum string expected by the backend `request-otp` endpoint.
  final String apiValue;

  /// Associates each Dart enum value with its backend API string.
  const OtpPurpose(this.apiValue);
}

/// University domain & safe account lookup result from `/auth/resolve-domain`.
class DomainResolution {
  /// Whether the email domain is permitted to sign in or register.
  final bool allowed;

  /// Whether the university domain exists in the platform directory.
  final bool isRegistered;

  /// True when the email uses `@gmail.com` (individual account path).
  final bool isGmail;

  /// True when the email belongs to an institutional/university domain.
  final bool isUniversity;
  final String? domain;
  final String? universityId;
  final String? universityName;
  final String? universityShortCode;

  /// Indicates if an account already exists for this email (`null` if unknown).
  final bool? accountExists;

  /// Indicates if an existing account already has a password configured.
  final bool? hasPassword;

  /// True if the email corresponds to a registered university administrator.
  final bool isUniversityAdmin;
  final String? accountRole;

  /// True when domain resolution failed locally due to connectivity/API timeout.
  final bool isNetworkError;
  final String? errorMessage;

  /// Creates a `DomainResolution` describing domain eligibility and account state.
  const DomainResolution({
    required this.allowed,
    required this.isRegistered,
    this.isGmail = false,
    this.isUniversity = false,
    this.domain,
    this.universityId,
    this.universityName,
    this.universityShortCode,
    this.accountExists,
    this.hasPassword,
    this.isUniversityAdmin = false,
    this.accountRole,
    this.isNetworkError = false,
    this.errorMessage,
  });

  /// Parses the `/auth/resolve-domain` JSON payload into a `DomainResolution`.
  factory DomainResolution.fromJson(Map<String, dynamic> json) {
    // University details may be nested under `university` or flattened at the top level.
    final uni = json['university'] as Map<String, dynamic>?;
    return DomainResolution(
      allowed: json['allowed'] as bool? ?? false,
      isRegistered: json['isRegistered'] as bool? ?? false,
      isGmail: json['isGmail'] as bool? ?? false,
      isUniversity: json['isUniversity'] as bool? ?? false,
      domain: json['domain'] as String?,
      universityId: uni?['id'] as String?,
      universityName:
          (json['universityName'] as String?) ?? (uni?['name'] as String?),
      universityShortCode: uni?['shortCode'] as String?,
      accountExists: json['accountExists'] as bool?,
      hasPassword: json['hasPassword'] as bool?,
      isUniversityAdmin: json['isUniversityAdmin'] as bool? ?? false,
      accountRole: json['accountRole'] as String?,
      errorMessage: json['errorMessage'] as String?,
    );
  }
}

/// Result returned when verifying an OTP code.
class OtpVerificationResult {
  /// Authenticated or newly verified user profile.
  final UserModel user;

  /// When true, the UI routes to the Create Password step before entering the app.
  final bool requiresPasswordSetup;

  /// Optional status message returned by the backend.
  final String? message;

  /// Creates an `OtpVerificationResult`.
  const OtpVerificationResult({
    required this.user,
    required this.requiresPasswordSetup,
    this.message,
  });
}

/// Payload used when claiming and creating a new university organisation.
class UniversityClaimRequest {
  final String universityName;
  final String shortCode;
  final String contactName;
  final String contactEmail;
  final String domain;
  final String otp;
  final String password;

  /// Creates a `UniversityClaimRequest` payload for campus admin onboarding.
  const UniversityClaimRequest({
    required this.universityName,
    required this.shortCode,
    required this.contactName,
    required this.contactEmail,
    required this.domain,
    required this.otp,
    required this.password,
  });

  /// Consumer email domains that cannot be claimed as an institutional university.
  static const Set<String> blockedConsumerDomains = {
    'gmail.com',
    'yahoo.com',
    'outlook.com',
    'hotmail.com',
    'icloud.com',
    'proton.me',
    'protonmail.com',
    'aol.com',
  };

  /// Generates a 2-to-4-letter uppercase short code from `name` (defaults to `CAMP`).
  static String deriveShortCode(String name) {
    final letters = name.replaceAll(RegExp(r'[^a-zA-Z]'), '').toUpperCase();
    if (letters.length < 2) return 'CAMP';
    return letters.length >= 4 ? letters.substring(0, 4) : letters;
  }

  /// Strips protocol (`http://`, `https://`), `www.`, and trailing slashes from a domain.
  static String cleanDomain(String raw) {
    return raw
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^https?://', caseSensitive: false), '')
        .replaceFirst(RegExp(r'^www\.', caseSensitive: false), '')
        .replaceAll(RegExp(r'/+$'), '');
  }

  /// Returns true if `domain` is a public consumer email provider rather than a campus domain.
  static bool isBlockedConsumerDomain(String domain) {
    return blockedConsumerDomains.contains(cleanDomain(domain));
  }

  /// Checks whether the claimed `domain` matches or is a subdomain of `emailDomain`.
  static bool isDomainRelated(String domain, String emailDomain) {
    final d = cleanDomain(domain);
    final ed = cleanDomain(emailDomain);
    if (d.isEmpty || ed.isEmpty) return false;
    return d == ed || d.endsWith('.$ed');
  }

  /// Mirrors `isStudentEmail` in campus-api (`university.service.ts`).
  static bool isStudentEmail(String email) {
    final parts = email.trim().toLowerCase().split('@');
    if (parts.length != 2) return false;
    final localPart = parts[0];
    final domainPart = parts[1];
    if (localPart.isEmpty || domainPart.isEmpty) return false;

    // Flag explicit student mail subdomains commonly issued by universities.
    if (domainPart.startsWith('student.') ||
        domainPart.contains('.std.') ||
        domainPart.contains('.student.')) {
      return true;
    }

    // Match common university roll-number / student-ID patterns in the local part.
    return RegExp(r'^[a-z]{0,4}\d{4,8}[a-z0-9]*$', caseSensitive: false)
            .hasMatch(localPart) ||
        RegExp(r'^\d{2,4}[a-z]{2,5}\d{2,5}$', caseSensitive: false)
            .hasMatch(localPart) ||
        RegExp(r'\d{5,}').hasMatch(localPart);
  }

  /// Serializes this claim request into the JSON body expected by `/auth/claim-university`.
  Map<String, dynamic> toJson() => {
        'name': universityName.trim(),
        'shortCode': shortCode.trim().isEmpty
            ? deriveShortCode(universityName)
            : shortCode.trim().toUpperCase(),
        'contactName': contactName.trim(),
        'contactEmail': contactEmail.trim().toLowerCase(),
        'domains': [cleanDomain(domain)],
        'otp': otp.trim(),
        'password': password,
      };
}

/// Password rule checklist helper shared by signup, reset, and org setup.
class PasswordRequirements {
  /// True when the password is at least 8 characters long.
  final bool hasMinLength;

  /// True when the password contains at least one uppercase A-Z letter.
  final bool hasUppercase;

  /// True when the password contains at least one digit or special symbol.
  final bool hasNumberOrSymbol;

  /// Creates a `PasswordRequirements` snapshot of satisfied complexity rules.
  const PasswordRequirements({
    required this.hasMinLength,
    required this.hasUppercase,
    required this.hasNumberOrSymbol,
  });

  /// Evaluates `password` against all three complexity rules.
  factory PasswordRequirements.evaluate(String password) {
    return PasswordRequirements(
      hasMinLength: password.length >= 8,
      hasUppercase: RegExp(r'[A-Z]').hasMatch(password),
      hasNumberOrSymbol: RegExp(r'[0-9!@#$%^&*(),.?":{}|<>_\-+=\[\]\\\/~`]')
          .hasMatch(password),
    );
  }

  /// Returns true when every required password rule is satisfied.
  bool get isStrong => hasMinLength && hasUppercase && hasNumberOrSymbol;
}
