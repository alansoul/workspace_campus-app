class ApiEndpoints {
  ApiEndpoints._();

  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://workspace-campus-api.onrender.com/api',
  );
  static String get socketUrl => baseUrl.replaceFirst(RegExp(r'/api/?$'), '');

  /// Ensures remote endpoints use TLS (cleartext HTTP allowed only for local dev loopback).
  static bool isSecureEndpoint(String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;
    if (uri.scheme == 'https') return true;
    return uri.scheme == 'http' &&
        (uri.host == 'localhost' ||
            uri.host == '127.0.0.1' ||
            uri.host == '10.0.2.2');
  }

  // IAM & Auth
  static const String login = '/auth/login';
  static const String me = '/auth/me';
  static const String resolveDomain = '/auth/resolve-domain';
  static const String otpChallenge = '/auth/otp/challenge';
  static const String requestOtp = '/auth/otp/request';
  static const String verifyOtp = '/auth/otp/verify';
  static const String setPassword = '/auth/password/set';
  static const String resetPassword = '/auth/password/reset';
  static const String verifyAndRegister = '/auth/verify-and-register';
  static const String googleOAuth = '/auth/google';
  static const String logout = '/auth/logout';
  static const String refresh = '/auth/refresh';

  // University Organisation Onboarding
  static const String requestUniversityOtp = '/universities/request-otp';
  static const String claimUniversity = '/universities/claim';

  // Academics & Full University Suite
  static const String timetable = '/university/timetable';
  static const String attendance = '/university/attendance';
  static const String logAttendance = '/university/attendance/log';
  static const String adjustAttendance = '/university/attendance/adjust';
  static String deleteAttendance(String subjectName) =>
      '/university/attendance/${Uri.encodeComponent(subjectName)}';
  static const String notices = '/university/notices';
  static const String assignments = '/university/assignments';
  static String assignmentStatus(String id) =>
      '/university/assignments/${Uri.encodeComponent(id)}/status';
  static const String practicals = '/university/practicals';
  static String practicalComplete(String id) =>
      '/university/practicals/${Uri.encodeComponent(id)}/complete';
  static const String exams = '/university/exams';
  static const String notes = '/university/notes';
  static String noteDownload(String id) =>
      '/university/notes/${Uri.encodeComponent(id)}/download';
  static const String questions = '/university/questions';
  static const String tasks = '/university/tasks';
  static String taskById(String id) =>
      '/university/tasks/${Uri.encodeComponent(id)}';
  static const String events = '/university/events';
  static String eventInterest(String id) =>
      '/university/events/${Uri.encodeComponent(id)}/interest';
  static const String resources = '/university/resources';
  static const String faculty = '/university/faculty';
  static const String lostFound = '/university/lost-found';
  static String lostFoundStatus(String id) =>
      '/university/lost-found/${Uri.encodeComponent(id)}/status';
  static const String complaints = '/university/complaints';
  static String complaintStatus(String id) =>
      '/university/complaints/${Uri.encodeComponent(id)}/status';
  static const String academicSummary = '/university/summary';
  static const String gmailStatus = '/university/auth/google-gmail/status';
  static const String gmailConnectUrl = '/university/auth/google-gmail/connect-url';
  static const String emailSyncRun = '/university/email-sync/run';

  // Administration
  static const String adminOverview = '/admin/overview';
  static const String adminUsers = '/admin/users';
  static String adminUserStatus(String id) =>
      '/admin/users/${Uri.encodeComponent(id)}/status';
  static String adminComplaintStatus(String id) =>
      '/admin/complaints/${Uri.encodeComponent(id)}/status';

  // Chat
  static const String channels = '/chat/channels';
  static const String directChats = '/chat/direct';
  static const String liveKitToken = '/chat/livekit/token';
  static const String upload = '/chat/upload';

  // Freelance & Escrow
  static const String gigs = '/freelance/gigs';
  static String gigProposals(String gigId) =>
      '/freelance/gigs/${Uri.encodeComponent(gigId)}/proposals';
  static String acceptProposal(String gigId, String proposalId) =>
      '/freelance/gigs/${Uri.encodeComponent(gigId)}/proposals/${Uri.encodeComponent(proposalId)}/accept';
  static const String freelanceContracts = '/freelance/contracts';
  static String releaseEscrow(String escrowId) =>
      '/freelance/escrow/${Uri.encodeComponent(escrowId)}/release';

  // AI Copilot
  static const String aiChat = '/ai/chat';
  static const String copilotChat = '/copilot/chat';
  static const String copilotSuggestions = '/copilot/suggestions';
  static const String copilotModels = '/copilot/models';
}
