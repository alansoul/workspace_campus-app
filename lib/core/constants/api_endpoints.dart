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
  static const String wsToken = '/auth/ws-token';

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
  static const String gmailConnectUrl =
      '/university/auth/google-gmail/connect-url';
  static const String emailSyncRun = '/university/email-sync/run';

  // Administration
  static const String adminOverview = '/admin/overview';
  static const String adminUsers = '/admin/users';
  static String adminUserStatus(String id) =>
      '/admin/users/${Uri.encodeComponent(id)}/status';
  static String adminComplaintStatus(String id) =>
      '/admin/complaints/${Uri.encodeComponent(id)}/status';

  // Chat & Northstar Circle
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

  // Phase 3: Communities, Categories, Roles, Overrides, Invites, Moderation, Threads & Forums
  static const String circleCommunities = '/circle/communities';
  static String circleCommunityById(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}';
  static String circleCommunityJoin(String id) =>
      '/circle/communities/${Uri.encodeComponent(id)}/join';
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

  // Freelance & Escrow
  static const String gigs = '/freelance/gigs';
  static String gigProposals(String gigId) =>
      '/freelance/gigs/${Uri.encodeComponent(gigId)}/proposals';
  static String acceptProposal(String gigId, String proposalId) =>
      '/freelance/gigs/${Uri.encodeComponent(gigId)}/proposals/${Uri.encodeComponent(proposalId)}/accept';
  static const String freelanceContracts = '/freelance/contracts';
  static String releaseEscrow(String escrowId) =>
      '/freelance/escrow/${Uri.encodeComponent(escrowId)}/release';

  // Northstar Marketplace, Role Switching, Teams & Finance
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

  // AI Copilot
  static const String aiChat = '/ai/chat';
  static const String copilotChat = '/copilot/chat';
  static const String copilotSuggestions = '/copilot/suggestions';
  static const String copilotModels = '/copilot/models';
}
