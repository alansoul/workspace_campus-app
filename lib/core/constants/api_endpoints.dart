// ============================================================================
// api_endpoints.dart
// Purpose: Central registry of backend API route paths, base/socket URLs,
//          and endpoint transport-security checks.
// Role in app: Consumed by `apiClientProvider` (`Dio` baseUrl), `AuthInterceptor`,
//              Socket.IO setup, and feature repositories across mobile & desktop.
// ============================================================================

/// Static namespace holding every REST endpoint path and URL builder used by
/// the Campus / Northstar client.
class ApiEndpoints {
  /// Private constructor prevents accidental instantiation; access members statically.
  ApiEndpoints._();

  /// Base REST API URL, overridable at build/run time via `--dart-define=API_URL=...`.
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://workspace-campus-api-s0d3.onrender.com/api',
  );

  /// Derives the root Socket.IO server URL by stripping any trailing `/api` path segment.
  static String get socketUrl => baseUrl.replaceFirst(RegExp(r'/api/?$'), '');

  /// Ensures remote endpoints use TLS (cleartext HTTP allowed only for local dev loopback).
  static bool isSecureEndpoint(String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    // Reject malformed URLs or relative paths lacking a scheme and host.
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;
    // Always allow HTTPS in production and staging.
    if (uri.scheme == 'https') return true;
    // Permit plain HTTP only for local loopbacks (10.0.2.2 maps to host machine in Android emulator).
    return uri.scheme == 'http' &&
        (uri.host == 'localhost' ||
            uri.host == '127.0.0.1' ||
            uri.host == '10.0.2.2');
  }

  // IAM & Auth: login, OTP challenges, OAuth, token lifecycle, and linked campus emails.
  // Dynamic helpers use `Uri.encodeComponent` to safely escape IDs in path segments.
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
  static const String wsToken = '/auth/ws-token';
  static const String campusLinkRequest = '/auth/campus/link/request';
  static const String campusLinkVerify = '/auth/campus/link/verify';
  static const String campusUnlink = '/auth/campus/unlink';
  static const String linkedEmails = '/auth/linked-emails';
  static const String linkedEmailsRequest = '/auth/linked-emails/request';
  static const String linkedEmailsVerify = '/auth/linked-emails/verify';
  /// Builds the endpoint for removing a specific linked email by `id`.
  static String removeLinkedEmail(String id) =>
      '/auth/linked-emails/${Uri.encodeComponent(id)}';

  // University Organisation Onboarding: domain claim & OTP verification flows
  static const String requestUniversityOtp = '/universities/request-otp';
  static const String claimUniversity = '/universities/claim';

  // Academics & Full University Suite: schedules, attendance, coursework, campus
  // utilities, Google Gmail/Drive integrations, and student verification endpoints.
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
  // Google Gmail & Drive sync connectors and file downloads
  static const String gmailStatus = '/university/auth/google-gmail/status';
  static const String gmailConnectUrl =
      '/university/auth/google-gmail/connect-url';
  static const String gmailDisconnect = '/university/auth/google-gmail';
  static const String emailSyncRun = '/university/email-sync/run';
  static const String driveStatus = '/university/auth/google-drive/status';
  static const String driveConnectUrl =
      '/university/auth/google-drive/connect-url';
  static const String driveDisconnect = '/university/auth/google-drive';
  static const String driveSyncRun = '/university/drive-sync/run';
  static String driveFileDownload(String fileId) =>
      '/university/drive/files/${Uri.encodeComponent(fileId)}/download';
  static const String subjects = '/university/subjects';
  static String subjectById(String id) =>
      '/university/subjects/${Uri.encodeComponent(id)}';
  static String examById(String id) =>
      '/university/exams/${Uri.encodeComponent(id)}';
  static String practicalById(String id) =>
      '/university/practicals/${Uri.encodeComponent(id)}';
  static String assignmentById(String id) =>
      '/university/assignments/${Uri.encodeComponent(id)}';
  static const String whatsappParseAndSync =
      '/university/whatsapp/parse-and-sync';
  static const String universityAssetsUpload = '/university/assets/upload';
  // Student profile verification and admin review routes
  static const String studentProfileMe = '/university/student-profile/me';
  static const String studentProfileVerificationSubmit =
      '/university/student-profile/verification/submit';
  static String studentProfilePublic(String userId) =>
      '/university/student-profile/public/${Uri.encodeComponent(userId)}';
  static const String adminStudentVerifications =
      '/admin/control/student-verifications';
  static String adminReviewStudentVerification(String userId) =>
      '/admin/control/student-verifications/${Uri.encodeComponent(userId)}';

  // Administration: legacy/core campus admin metrics, user status, and complaints
  static const String adminOverview = '/admin/overview';
  static const String adminUsers = '/admin/users';
  static String adminUserStatus(String id) =>
      '/admin/users/${Uri.encodeComponent(id)}/status';
  static String adminComplaintStatus(String id) =>
      '/admin/complaints/${Uri.encodeComponent(id)}/status';

  // Chat & Northstar Circle: channels, DMs, LiveKit media, profiles, calls, search, and locations
  static const String channels = '/chat/channels';
  static const String directChats = '/chat/direct';
  static const String liveKitToken = '/chat/livekit/token';
  static const String upload = '/chat/upload';
  static const String circleMe = '/circle/me';
  static String circleUserProfile(String userId) =>
      '/circle/users/${Uri.encodeComponent(userId)}';
  static const String circleProfile = '/circle/profile';
  static const String circlePreferences = '/circle/preferences';
  static const String circleDevices = '/circle/devices';
  static String circleDeviceById(String id) =>
      '/circle/devices/${Uri.encodeComponent(id)}';
  static const String circleBlocks = '/circle/blocks';
  static String circleBlockUser(String userId) =>
      '/circle/blocks/${Uri.encodeComponent(userId)}';
  static const String circleConversations = '/circle/conversations';
  static String circleConversationMessages(String channelId) =>
      '/circle/conversations/${Uri.encodeComponent(channelId)}/messages';
  static String circleConversationPins(String channelId) =>
      '/circle/conversations/${Uri.encodeComponent(channelId)}/pins';
  static String circleConversationRead(String channelId) =>
      '/circle/conversations/${Uri.encodeComponent(channelId)}/read';
  static String circleConversationDraft(String channelId) =>
      '/circle/conversations/${Uri.encodeComponent(channelId)}/draft';
  static String circleMessageReactions(String messageId) =>
      '/circle/messages/${Uri.encodeComponent(messageId)}/reactions';
  static String circleMessagePin(String messageId) =>
      '/circle/messages/${Uri.encodeComponent(messageId)}/pin';
  static String circleMessageSave(String messageId) =>
      '/circle/messages/${Uri.encodeComponent(messageId)}/save';
  static String circleMessageForward(String messageId) =>
      '/circle/messages/${Uri.encodeComponent(messageId)}/forward';
  static const String circleSaved = '/circle/saved';
  // Voice/video call lifecycle, participant signaling, and call transfers
  static const String circleCallsActive = '/circle/calls/active';
  static const String circleCallsStart = '/circle/calls/start';
  static String circleCallToken(String channelId) =>
      '/circle/calls/${Uri.encodeComponent(channelId)}/token';
  static String circleCallParticipant(String sessionId) =>
      '/circle/calls/${Uri.encodeComponent(sessionId)}/participant';
  static String circleCallTransfer(String sessionId) =>
      '/circle/calls/${Uri.encodeComponent(sessionId)}/transfer';
  static String circleCallLeave(String sessionId) =>
      '/circle/calls/${Uri.encodeComponent(sessionId)}/leave';
  static const String circleSearchMessages = '/circle/search/messages';
  static const String circleSearchUsers = '/circle/search/users';
  static const String circleFiles = '/circle/files';
  static const String circleEvents = '/circle/events';
  static String circleMessageById(String messageId) =>
      '/circle/messages/${Uri.encodeComponent(messageId)}';
  static const String circleLocationsSearch = '/circle/locations/search';
  static const String circleLocationsReverse = '/circle/locations/reverse';
  static const String circleLocationsMe = '/circle/locations/me';
  static const String circleLocationsSend = '/circle/locations/send';

  // MCP & Gmail / GitHub Integrations: Model Context Protocol connectors and tool execution
  static const String mcpConnectors = '/mcp/connectors';
  static const String mcpGithubConnectUrl = '/mcp/github/connect-url';
  static const String mcpGithubToken = '/mcp/github/token';
  static const String mcpGithubRepos = '/mcp/github/repos';
  static const String mcpGithub = '/mcp/github';
  static const String mcpExecute = '/mcp/execute';

  // Phase 3: Communities, Categories, Roles, Overrides, Invites, Moderation, Threads & Forums
  static const String circleCommunities = '/circle/communities';
  static String circleCommunityById(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}';
  static String circleCommunityJoin(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/join';
  /// Normalizes invite `code` (trimmed and uppercased) before joining a Circle community.
  static String circleCommunityInviteJoin(String code) =>
      '/circle/communities/invites/${Uri.encodeComponent(code.trim().toUpperCase())}/join';
  static String circleCommunityLeave(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/leave';
  static String circleCommunityRead(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/read';
  static String circleCommunityCategories(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/categories';
  static String circleCommunityChannels(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/channels';
  static String circleChannelSettings(String channelId) =>
      '/circle/channels/${Uri.encodeComponent(channelId)}/settings';
  static String circleCommunityRoles(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/roles';
  static String circleCommunityRoleById(String id, String roleId) =>
      '/circle/communities/${Uri.encodeComponent(id)}/roles/${Uri.encodeComponent(roleId)}';
  static String circleCommunityMemberRoles(String id, String userId) =>
      '/circle/communities/${Uri.encodeComponent(id)}/members/${Uri.encodeComponent(userId)}/roles';
  static String circleChannelOverride(String channelId, String roleId) =>
      '/circle/channels/${Uri.encodeComponent(channelId)}/overrides/${Uri.encodeComponent(roleId)}';
  static String circleChannelEffectivePermissions(String channelId) =>
      '/circle/channels/${Uri.encodeComponent(channelId)}/effective-permissions';
  static String circleCommunityInvites(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/invites';
  static String circleCommunityInviteById(String id, String inviteId) =>
      '/circle/communities/${Uri.encodeComponent(id)}/invites/${Uri.encodeComponent(inviteId)}';
  static String circleCommunityKick(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/moderate/kick';
  static String circleCommunityBan(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/moderate/ban';
  static String circleCommunityMute(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/moderate/mute';
  static String circleChannelThreads(String channelId) =>
      '/circle/channels/${Uri.encodeComponent(channelId)}/threads';
  static String circleThreadMessages(String threadId) =>
      '/circle/threads/${Uri.encodeComponent(threadId)}/messages';
  static String circleThreadById(String threadId) =>
      '/circle/threads/${Uri.encodeComponent(threadId)}';
  static String circleChannelForumPosts(String channelId) =>
      '/circle/channels/${Uri.encodeComponent(channelId)}/forum-posts';
  static String circleForumPostById(String postId) =>
      '/circle/forum-posts/${Uri.encodeComponent(postId)}';

  // Phase 2: Rich Media (GIFs, Stickers, Interactive Polls)
  static const String circleMediaGifs = '/circle/media/gifs';
  static const String circleMediaStickers = '/circle/media/stickers';
  static String circleMediaStickerById(String stickerId) =>
      '/circle/media/stickers/${Uri.encodeComponent(stickerId)}';
  static String circleChannelPolls(String channelId) =>
      '/circle/channels/${Uri.encodeComponent(channelId)}/polls';
  static String circlePollVote(String pollId) =>
      '/circle/polls/${Uri.encodeComponent(pollId)}/vote';
  static String circlePollClose(String pollId) =>
      '/circle/polls/${Uri.encodeComponent(pollId)}/close';

  // Phase 4 & 5: Call History, Call Links, Scheduled Calls & 24h Status Updates
  static const String circleCallsHistory = '/circle/calls/history';
  static const String circleCallsLinks = '/circle/calls/links';
  static String circleCallsLinkById(String linkId) =>
      '/circle/calls/links/${Uri.encodeComponent(linkId)}';
  static const String circleStatusFeed = '/circle/status/feed';
  static const String circleStatus = '/circle/status';
  static String circleStatusView(String statusId) =>
      '/circle/status/${Uri.encodeComponent(statusId)}/view';
  static String circleStatusById(String statusId) =>
      '/circle/status/${Uri.encodeComponent(statusId)}';
  static String circleStatusMute(String userId) =>
      '/circle/status/mute/${Uri.encodeComponent(userId)}';

  // Phase 6 & 7: In-Chat UPI Payments, Events & Conversation Organization
  static String circleConversationState(String channelId) =>
      '/circle/conversations/${Uri.encodeComponent(channelId)}/state';
  static String circleChannelPayments(String channelId) =>
      '/circle/channels/${Uri.encodeComponent(channelId)}/payments';
  static String circlePaymentSubmitUtr(String paymentId) =>
      '/circle/payments/${Uri.encodeComponent(paymentId)}/submit-utr';
  static String circlePaymentMarkPaid(String paymentId) =>
      '/circle/payments/${Uri.encodeComponent(paymentId)}/confirm';
  static String circlePaymentRejectUtr(String paymentId) =>
      '/circle/payments/${Uri.encodeComponent(paymentId)}/reject-utr';
  static String circlePaymentGatewayOrder(String paymentId) =>
      '/circle/payments/${Uri.encodeComponent(paymentId)}/gateway-order';
  static String circlePaymentSandboxCapture(String paymentId) =>
      '/circle/payments/${Uri.encodeComponent(paymentId)}/sandbox-capture';
  static String circlePaymentCancel(String paymentId) =>
      '/circle/payments/${Uri.encodeComponent(paymentId)}/cancel';
  static String circleChannelEvents(String channelId) =>
      '/circle/channels/${Uri.encodeComponent(channelId)}/events';
  static String circleEventRsvp(String eventId) =>
      '/circle/events/${Uri.encodeComponent(eventId)}/rsvp';

  // Freelance & Escrow: legacy gig/proposal shortcuts and escrow release
  static const String gigs = '/freelance/gigs';
  static String gigProposals(String gigId) =>
      '/freelance/gigs/${Uri.encodeComponent(gigId)}/proposals';
  static String acceptProposal(String gigId, String proposalId) =>
      '/freelance/gigs/${Uri.encodeComponent(gigId)}/proposals/${Uri.encodeComponent(proposalId)}/accept';
  static const String freelanceContracts = '/freelance/contracts';
  static String releaseEscrow(String escrowId) =>
      '/freelance/escrow/${Uri.encodeComponent(escrowId)}/release';

  // Northstar Marketplace, Role Switching, Teams & Finance: jobs, proposals, contracts,
  // milestones, escrow payouts, portfolios, talent directory, orgs, and marketplace admin.
  static const String switchWorkspaceMode = '/auth/switch-mode';
  static const String authSessions = '/auth/sessions';
  static String authSessionById(String id) =>
      '/auth/sessions/${Uri.encodeComponent(id)}';
  static const String freelanceCategories = '/freelance/categories';
  static const String jobs = '/freelance/jobs';
  static String jobDetail(String id) =>
      '/freelance/jobs/${Uri.encodeComponent(id)}';
  static String jobProposals(String id) =>
      '/freelance/jobs/${Uri.encodeComponent(id)}/proposals';
  static String acceptJobProposal(String id) =>
      '/freelance/proposals/${Uri.encodeComponent(id)}/accept';
  static const String myProposals = '/freelance/proposals/mine';
  static const String savedJobs = '/freelance/jobs/saved';
  static String saveJob(String id) =>
      '/freelance/jobs/${Uri.encodeComponent(id)}/save';
  static String proposalStatus(String id) =>
      '/freelance/proposals/${Uri.encodeComponent(id)}/status';
  static String contractDetail(String id) =>
      '/freelance/contracts/${Uri.encodeComponent(id)}';
  static String contractTasks(String id) =>
      '/freelance/contracts/${Uri.encodeComponent(id)}/tasks';
  static String contractTaskById(String contractId, String taskId) =>
      '/freelance/contracts/${Uri.encodeComponent(contractId)}/tasks/${Uri.encodeComponent(taskId)}';
  static String contractTimeEntries(String id) =>
      '/freelance/contracts/${Uri.encodeComponent(id)}/time-entries';
  static String contractReviews(String id) =>
      '/freelance/contracts/${Uri.encodeComponent(id)}/reviews';
  static String contractDisputes(String id) =>
      '/freelance/contracts/${Uri.encodeComponent(id)}/disputes';
  // Milestone execution, deliverables, review, and payment funding/release
  static String milestoneStart(String id) =>
      '/freelance/milestones/${Uri.encodeComponent(id)}/start';
  static String milestoneDeliverables(String id) =>
      '/freelance/milestones/${Uri.encodeComponent(id)}/deliverables';
  static String milestoneReview(String id) =>
      '/freelance/milestones/${Uri.encodeComponent(id)}/review';
  static String milestoneFundOrder(String id) =>
      '/finance/milestones/${Uri.encodeComponent(id)}/fund-order';
  static String milestoneRelease(String id) =>
      '/finance/milestones/${Uri.encodeComponent(id)}/release';
  static String sandboxCapturePayment(String id) =>
      '/finance/sandbox/payments/${Uri.encodeComponent(id)}/capture';
  static const String financeOverview = '/finance/overview';
  static const String providerAccounts = '/finance/provider-accounts';
  static const String withdrawPayout = '/finance/payouts/withdraw';
  static const String profilesMe = '/freelance/profiles/me';
  static const String freelancerProfile = '/freelance/profiles/freelancer';
  static const String publishFreelancerProfile =
      '/freelance/profiles/freelancer/publish';
  static const String uploadProfileMedia = '/freelance/profiles/media/upload';
  static String publicPortfolioProfile(String slugOrUserId) =>
      '/freelance/profile/public/${Uri.encodeComponent(slugOrUserId)}';
  static const String portfolio = '/freelance/portfolio';
  static String portfolioById(String id) =>
      '/freelance/portfolio/${Uri.encodeComponent(id)}';
  static const String portfolioReorder = '/freelance/portfolio/reorder';
  static const String clientProfile = '/freelance/profiles/client';
  static const String freelanceAnalytics = '/freelance/analytics/me';
  static const String freelanceReviews = '/freelance/reviews/me';
  static const String publicTalent = '/freelance/talent';
  static const String savedTalent = '/freelance/talent/saved';
  static String publicTalentDetail(String userId) =>
      '/freelance/talent/${Uri.encodeComponent(userId)}';
  static String saveTalent(String userId) =>
      '/freelance/talent/${Uri.encodeComponent(userId)}/save';
  static const String myOrganizations = '/organizations/mine';
  static const String organizations = '/organizations';
  static String organizationOverview(String id) =>
      '/organizations/${Uri.encodeComponent(id)}/overview';
  static String organizationMembers(String id) =>
      '/organizations/${Uri.encodeComponent(id)}/members';
  // Marketplace admin moderation, disputes, KYC, payouts, and reconciliation
  static const String adminMarketplaceOverview = '/admin/marketplace/overview';
  static const String adminMarketplaceDisputes = '/admin/marketplace/disputes';
  static String adminResolveDispute(String id) =>
      '/admin/marketplace/disputes/${Uri.encodeComponent(id)}/resolve';
  static const String adminMarketplaceKycReview =
      '/admin/marketplace/kyc/review';
  static const String adminMarketplaceAuditLogs =
      '/admin/marketplace/audit-logs';
  static const String adminMarketplaceReconcile =
      '/admin/marketplace/reconcile';
  static const String adminMarketplaceModerate = '/admin/marketplace/moderate';
  static const String adminMarketplacePayments = '/admin/marketplace/payments';
  static String adminMarketplaceRefundPayment(String paymentId) =>
      '/admin/marketplace/payments/${Uri.encodeComponent(paymentId)}/refund';
  static const String adminMarketplacePayouts = '/admin/marketplace/payouts';
  static String adminMarketplaceReviewPayout(String payoutId) =>
      '/admin/marketplace/payouts/${Uri.encodeComponent(payoutId)}/review';
  static const String adminMarketplaceRefunds = '/admin/marketplace/refunds';
  static const String adminMarketplaceWebhooks = '/admin/marketplace/webhooks';
  static const String adminMarketplaceInvoices = '/admin/marketplace/invoices';

  // Admin Control Centre (/admin/control/*) & Support Intake (/support/*)
  // Full platform governance, user/agency/university management, tickets, and audit logs.
  static const String adminControlOverview = '/admin/control/overview';
  static const String adminControlSystemHealth = '/admin/control/system-health';
  static const String adminControlUsers = '/admin/control/users';
  static String adminControlUserDetail(String id) =>
      '/admin/control/users/${Uri.encodeComponent(id)}';
  static String adminControlUserGovernance(String id) =>
      '/admin/control/users/${Uri.encodeComponent(id)}/governance';
  static String adminControlUserVerifyStudent(String id) =>
      '/admin/control/users/${Uri.encodeComponent(id)}/verify-student';
  static String adminControlUserRevokeSessions(String id) =>
      '/admin/control/users/${Uri.encodeComponent(id)}/revoke-sessions';
  static String adminControlUserRole(String id) =>
      '/admin/control/users/${Uri.encodeComponent(id)}/role';
  static const String adminControlAgencies = '/admin/control/agencies';
  static String adminControlVerifyAgency(String id) =>
      '/admin/control/agencies/${Uri.encodeComponent(id)}/verify';
  static const String adminControlUniversities = '/admin/control/universities';
  static String adminControlUniversityStatus(String id) =>
      '/admin/control/universities/${Uri.encodeComponent(id)}/status';
  static String adminControlUniversityDomains(String id) =>
      '/admin/control/universities/${Uri.encodeComponent(id)}/domains';
  static const String adminControlJobs = '/admin/control/jobs';
  static const String adminControlServices = '/admin/control/services';
  static const String adminControlReviews = '/admin/control/reviews';
  static const String adminControlPortfolios = '/admin/control/portfolios';
  static const String adminControlModerate = '/admin/control/moderate';
  static const String adminControlCategories = '/admin/control/categories';
  static const String adminControlContracts = '/admin/control/contracts';
  static String adminControlContractDetail(String id) =>
      '/admin/control/contracts/${Uri.encodeComponent(id)}';
  static const String adminControlTickets = '/admin/control/tickets';
  static String adminControlTicket(String id) =>
      '/admin/control/tickets/${Uri.encodeComponent(id)}';
  static const String adminControlReports = '/admin/control/reports';
  static String adminControlReport(String id) =>
      '/admin/control/reports/${Uri.encodeComponent(id)}';
  static const String adminControlSecurity = '/admin/control/security';
  static const String adminControlAuditLogs = '/admin/control/audit-logs';
  static const String adminControlSettings = '/admin/control/settings';
  static const String supportTickets = '/support/tickets';
  static const String supportReports = '/support/reports';

  // AI Copilot: general AI chat and workspace-aware copilot endpoints
  static const String aiChat = '/ai/chat';
  static const String copilotChat = '/copilot/chat';
  static const String copilotSuggestions = '/copilot/suggestions';
  static const String copilotModels = '/copilot/models';
}
