// ============================================================================
// user_model.dart
// Purpose: Immutable client-side representation of the authenticated user,
//          including academic profile, linked campus email, and workspace role.
// Role in app: Held inside `authControllerProvider` (`AsyncValue<UserModel?>`)
//              and read across navigation, profile, academics, and admin tabs.
// ============================================================================

/// Represents the authenticated Northstar user profile and tenant capabilities.
class UserModel {
  // Core account identity fields.
  final String id;
  final String email;
  final String username;
  final String fullName;
  final String role;
  final String? avatarUrl;

  // Institutional & academic metadata (present for campus-linked accounts).
  final String? universityId;
  final String? universityName;
  final String? branch;
  final int? semester;
  final String? section;
  final String? rollNumber;
  final double? cgpa;

  // Public profile details and social links.
  final String? bio;
  final String? phone;
  final List<String> skills;
  final String? githubUrl;
  final String? linkedinUrl;

  // Secondary campus verification & active workspace mode state.
  final String? institutionalEmail;
  final bool isEmailVerified;
  final String accountType;
  final String activeWorkspaceMode;
  final bool isAdminCapable;

  /// Creates an immutable `UserModel` instance.
  UserModel({
    required this.id,
    required this.email,
    required this.username,
    required this.fullName,
    required this.role,
    this.avatarUrl,
    this.universityId,
    this.universityName,
    this.branch,
    this.semester,
    this.section,
    this.rollNumber,
    this.cgpa,
    this.bio,
    this.phone,
    this.skills = const [],
    this.githubUrl,
    this.linkedinUrl,
    this.institutionalEmail,
    this.isEmailVerified = false,
    required this.accountType,
    this.activeWorkspaceMode = 'FREELANCER',
    this.isAdminCapable = false,
  });

  /// Returns a copy with updated `activeWorkspaceMode` or `avatarUrl`.
  /// Pass `clearAvatar: true` to explicitly reset `avatarUrl` back to `null`.
  UserModel copyWith({
    String? activeWorkspaceMode,
    String? avatarUrl,
    bool clearAvatar = false,
  }) {
    return UserModel(
      id: id,
      email: email,
      username: username,
      fullName: fullName,
      role: role,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      universityId: universityId,
      universityName: universityName,
      branch: branch,
      semester: semester,
      section: section,
      rollNumber: rollNumber,
      cgpa: cgpa,
      bio: bio,
      phone: phone,
      skills: skills,
      githubUrl: githubUrl,
      linkedinUrl: linkedinUrl,
      institutionalEmail: institutionalEmail,
      isEmailVerified: isEmailVerified,
      accountType: accountType,
      activeWorkspaceMode: activeWorkspaceMode ?? this.activeWorkspaceMode,
      isAdminCapable: isAdminCapable,
    );
  }

  /// Builds a `UserModel` from backend JSON, applying safe defaults for
  /// missing optional fields, fallback usernames, and admin capability flags.
  factory UserModel.fromJson(Map<String, dynamic> json) {
    final email = (json['email'] as String?) ?? '';
    // Derive a safe fallback handle from the email prefix if username/fullName are absent.
    final fallbackUsername =
        email.contains('@') ? email.split('@').first : 'campus_user';
    final rawSkills = json['skills'];
    final roleStr = (json['role'] as String?) ?? 'STUDENT';
    final caps = json['capabilities'];
    // Grant admin capabilities either from the server `capabilities` object or privileged roles.
    final adminCap = (caps is Map<String, dynamic> && caps['isAdminCapable'] == true) ||
        const [
          'ADMIN',
          'CAMPUS_ADMIN',
          'SUPER_ADMIN',
          'FINANCE_OPERATOR',
          'SUPPORT_OPERATOR',
        ].contains(roleStr);
    return UserModel(
      id: (json['id'] as String?) ?? '',
      email: email,
      username: (json['username'] as String?) ?? fallbackUsername,
      fullName: (json['fullName'] as String?) ??
          (json['name'] as String?) ??
          fallbackUsername,
      role: roleStr,
      avatarUrl: json['avatarUrl'] as String?,
      universityId: json['universityId'] as String?,
      universityName: json['universityName'] as String?,
      branch: json['branch'] as String?,
      semester: (json['semester'] as num?)?.toInt(),
      section: json['section'] as String?,
      rollNumber: json['rollNumber'] as String?,
      cgpa: (json['cgpa'] as num?)?.toDouble(),
      bio: json['bio'] as String?,
      phone: json['phone'] as String?,
      skills: rawSkills is List
          ? rawSkills.map((e) => e.toString()).toList()
          : const [],
      githubUrl: json['githubUrl'] as String?,
      linkedinUrl: json['linkedinUrl'] as String?,
      institutionalEmail: json['institutionalEmail'] as String?,
      isEmailVerified: json['isEmailVerified'] as bool? ?? false,
      // Infer institutional vs individual account type when `accountType` is omitted.
      accountType: json['accountType'] as String? ??
          (json['universityId'] != null ? 'INSTITUTIONAL' : 'INDIVIDUAL'),
      activeWorkspaceMode: (json['activeWorkspaceMode'] as String?) ?? 'FREELANCER',
      isAdminCapable: adminCap,
    );
  }
}
