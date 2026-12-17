// ============================================================================
// freelance_models.dart
// Purpose: Defines immutable data models, JSON parsers, and metric helpers for
//          campus gigs, marketplace jobs, proposals, escrow contracts, talent
//          profiles, wallet balances, and dual-sided analytics.
// Role in app: Pure data layer consumed by `FreelanceService` and rendered by
//              mobile and desktop freelance marketplace screens.
// ============================================================================

/// Represents a student freelancer's bid submitted on a `CampusGigModel` posting.
class GigProposalModel {
  final String id;

  /// Proposed total bid amount in whole rupees (non-minor units).
  final int bidAmount;
  final String coverLetter;
  final int deliveryDays;
  final String freelancerId;
  final String freelancerName;

  /// Creates an immutable `GigProposalModel` with safe defaults for optional metadata.
  const GigProposalModel({
    required this.id,
    required this.bidAmount,
    required this.coverLetter,
    this.deliveryDays = 7,
    this.freelancerId = '',
    this.freelancerName = 'Student Peer',
  });

  /// Parses a proposal JSON object returned by the gigs API, falling back to
  /// `'Student Peer'` when nested freelancer info is absent.
  factory GigProposalModel.fromJson(Map<String, dynamic> json) {
    // Extract the nested freelancer profile map safely if present.
    final fl = json['freelancer'];
    final name = fl is Map<String, dynamic>
        ? (fl['fullName'] as String?) ?? 'Student Peer'
        : 'Student Peer';
    return GigProposalModel(
      id: (json['id'] as String?) ?? '',
      bidAmount: (json['bidAmount'] as num?)?.toInt() ?? 0,
      coverLetter: (json['coverLetter'] as String?) ?? '',
      deliveryDays: (json['deliveryDays'] as num?)?.toInt() ?? 7,
      freelancerId: (json['freelancerId'] as String?) ?? '',
      freelancerName: name,
    );
  }
}

/// Represents a peer-to-peer campus gig listing along with its submitted proposals.
class CampusGigModel {
  final String id;
  final String title;
  final String description;

  /// Listed gig budget in whole rupees.
  final int budget;
  final String category;
  final String status;
  final String clientId;
  final String clientName;
  final int proposalCount;
  final List<GigProposalModel> proposals;

  /// Creates an immutable `CampusGigModel`.
  const CampusGigModel({
    required this.id,
    required this.title,
    required this.description,
    required this.budget,
    required this.category,
    this.status = 'OPEN',
    this.clientId = '',
    this.clientName = 'Campus Peer',
    this.proposalCount = 0,
    this.proposals = const [],
  });

  /// Deserializes a campus gig JSON payload, safely filtering malformed proposal entries.
  factory CampusGigModel.fromJson(Map<String, dynamic> json) {
    // Resolve client display name from the nested `client` object when provided.
    final clientMap = json['client'];
    final clientName = clientMap is Map<String, dynamic>
        ? (clientMap['fullName'] as String?) ?? 'Campus Peer'
        : 'Campus Peer';

    // Only parse elements that are JSON maps so unexpected list items do not throw.
    final rawProps = json['proposals'];
    final parsedProps = rawProps is List
        ? rawProps
            .whereType<Map<String, dynamic>>()
            .map(GigProposalModel.fromJson)
            .toList()
        : const <GigProposalModel>[];
    return CampusGigModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Untitled Gig',
      description: (json['description'] as String?) ?? '',
      budget: (json['budget'] as num?)?.toInt() ?? 0,
      category: (json['category'] as String?) ?? 'Fullstack',
      status: (json['status'] as String?) ?? 'OPEN',
      clientId: (json['clientId'] as String?) ?? '',
      clientName: clientName,
      proposalCount: rawProps is List ? rawProps.length : parsedProps.length,
      proposals: parsedProps,
    );
  }
}

/// Represents an actionable sprint task tracked inside an `EscrowContractModel`.
class ContractTaskModel {
  final String id;
  final String title;
  final String status;
  final String priority;

  /// Creates an immutable `ContractTaskModel` defaulting to `'TODO'` and `'MEDIUM'`.
  const ContractTaskModel({
    required this.id,
    required this.title,
    this.status = 'TODO',
    this.priority = 'MEDIUM',
  });

  /// Parses a contract sprint task from a JSON map.
  factory ContractTaskModel.fromJson(Map<String, dynamic> json) =>
      ContractTaskModel(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Task',
        status: (json['status'] as String?) ?? 'TODO',
        priority: (json['priority'] as String?) ?? 'MEDIUM',
      );
}

/// Represents a logged work session attached to an active escrow contract.
class ContractTimeEntryModel {
  final String id;
  final int durationMinutes;
  final String note;
  final bool isBillable;
  final String startedAt;

  /// Creates an immutable `ContractTimeEntryModel`.
  const ContractTimeEntryModel({
    required this.id,
    required this.durationMinutes,
    this.note = '',
    this.isBillable = true,
    this.startedAt = '',
  });

  /// Parses a time-tracking entry from a JSON map.
  factory ContractTimeEntryModel.fromJson(Map<String, dynamic> json) =>
      ContractTimeEntryModel(
        id: (json['id'] as String?) ?? '',
        durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
        note: (json['note'] as String?) ?? '',
        isBillable: json['isBillable'] as bool? ?? true,
        startedAt: (json['startedAt'] as String?) ?? '',
      );
}

/// Represents a single payment milestone and its deliverables within an escrow contract.
class EscrowMilestoneModel {
  final String id;
  final String title;

  /// Milestone payout value in whole rupees (converted from `amountMinor` when parsed).
  final int amount;
  final String status;
  final bool isCompleted;
  final List<Map<String, dynamic>> deliverables;

  /// Creates an immutable `EscrowMilestoneModel`.
  const EscrowMilestoneModel({
    required this.id,
    required this.title,
    required this.amount,
    this.status = 'CREATED',
    this.isCompleted = false,
    this.deliverables = const [],
  });

  /// Returns a copy of this milestone with updated completion state, status, or deliverables.
  EscrowMilestoneModel copyWith({
    bool? isCompleted,
    String? status,
    List<Map<String, dynamic>>? deliverables,
  }) {
    return EscrowMilestoneModel(
      id: id,
      title: title,
      amount: amount,
      status: status ?? this.status,
      isCompleted: isCompleted ?? this.isCompleted,
      deliverables: deliverables ?? this.deliverables,
    );
  }
}

/// Represents an escrow-backed contract connecting a client and a freelancer.
///
/// Supports both modern multi-milestone marketplace contracts and legacy
/// two-stage campus gig escrow payloads.
class EscrowContractModel {
  final String id;
  final String title;
  final String? clientId;
  final String? freelancerId;
  final String clientName;
  final String freelancerName;
  final String category;
  final String description;

  /// Total contract value in whole rupees.
  final int totalAmount;
  final String status; // 'FUNDS_HELD' | 'RELEASED' | 'REFUNDED' | 'ACTIVE' | 'COMPLETED'
  final bool isBackedByDb;
  final String? chatChannelId;
  final List<EscrowMilestoneModel> milestones;
  final List<ContractTaskModel> tasks;
  final List<ContractTimeEntryModel> timeEntries;
  final List<Map<String, dynamic>> disputes;
  final List<Map<String, dynamic>> reviews;

  /// Creates an immutable `EscrowContractModel`.
  const EscrowContractModel({
    required this.id,
    required this.title,
    this.clientId,
    this.freelancerId,
    required this.clientName,
    this.freelancerName = 'Specialist',
    required this.category,
    required this.description,
    required this.totalAmount,
    this.status = 'FUNDS_HELD',
    this.isBackedByDb = false,
    this.chatChannelId,
    required this.milestones,
    this.tasks = const [],
    this.timeEntries = const [],
    this.disputes = const [],
    this.reviews = const [],
  });

  /// Hydrates an `EscrowContractModel` from either the milestone contract API
  /// shape or the legacy campus-gig escrow shape.
  factory EscrowContractModel.fromApiContract(Map<String, dynamic> json) {
    final rawMilestones = json['milestones'];
    // Primary path: modern marketplace contracts include an explicit `milestones` array.
    if (rawMilestones is List) {
      final clientMap = (json['client'] as Map<String, dynamic>?) ?? const {};
      final freelancerMap =
          (json['freelancer'] as Map<String, dynamic>?) ?? const {};
      final status = (json['status'] as String?) ?? 'ACTIVE';
      final agreedMinor = (json['agreedPriceMinor'] as num?)?.toInt() ?? 0;

      // Convert each milestone's minor units (paise) to rupees and mark `'SETTLED'` as done.
      final parsedMs = rawMilestones.whereType<Map<String, dynamic>>().map((ms) {
        final msStatus = (ms['status'] as String?) ?? 'CREATED';
        final amountMinor = (ms['amountMinor'] as num?)?.toInt() ?? 0;
        final rawDelivs = ms['deliverables'];
        final parsedDelivs = rawDelivs is List
            ? rawDelivs.whereType<Map<String, dynamic>>().toList()
            : const <Map<String, dynamic>>[];
        return EscrowMilestoneModel(
          id: (ms['id'] as String?) ?? '',
          title: (ms['title'] as String?) ?? 'Milestone',
          amount: amountMinor ~/ 100,
          status: msStatus,
          isCompleted: msStatus == 'SETTLED',
          deliverables: parsedDelivs,
        );
      }).toList();

      // Parse nested sprint tasks, logged hours, disputes, and contract reviews.
      final rawTasks = json['tasks'];
      final parsedTasks = rawTasks is List
          ? rawTasks
              .whereType<Map<String, dynamic>>()
              .map(ContractTaskModel.fromJson)
              .toList()
          : const <ContractTaskModel>[];

      final rawTime = json['timeEntries'];
      final parsedTime = rawTime is List
          ? rawTime
              .whereType<Map<String, dynamic>>()
              .map(ContractTimeEntryModel.fromJson)
              .toList()
          : const <ContractTimeEntryModel>[];

      final rawDisputes = json['disputes'];
      final parsedDisputes = rawDisputes is List
          ? rawDisputes.whereType<Map<String, dynamic>>().toList()
          : const <Map<String, dynamic>>[];

      final rawReviews = json['reviews'];
      final parsedReviews = rawReviews is List
          ? rawReviews.whereType<Map<String, dynamic>>().toList()
          : const <Map<String, dynamic>>[];

      return EscrowContractModel(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Marketplace Contract',
        clientId: clientMap['id'] as String?,
        freelancerId: freelancerMap['id'] as String?,
        clientName: (clientMap['fullName'] as String?) ?? 'Client',
        freelancerName:
            (freelancerMap['fullName'] as String?) ?? 'Specialist',
        category: (json['contractType'] as String?) ?? 'MILESTONE',
        description:
            (json['terms'] as String?) ?? 'Milestone-protected agreement.',
        totalAmount: (agreedMinor / 100).round(),
        status: status,
        isBackedByDb: true,
        chatChannelId: json['chatChannelId'] as String?,
        milestones: parsedMs,
        tasks: parsedTasks,
        timeEntries: parsedTime,
        disputes: parsedDisputes,
        reviews: parsedReviews,
      );
    }

    // Fallback path: legacy gig escrow records lack milestones, so synthesize a
    // 50/50 two-stage milestone split from the parent gig and escrow status.
    final gig = (json['gig'] as Map<String, dynamic>?) ?? const {};
    final client = (gig['client'] as Map<String, dynamic>?) ?? const {};
    final status = (json['status'] as String?) ?? 'FUNDS_HELD';
    final amount = (json['amount'] as num?)?.toInt() ??
        (gig['budget'] as num?)?.toInt() ??
        0;
    final released = status == 'RELEASED';
    final half = (amount * 0.5).round();
    return EscrowContractModel(
      id: (json['id'] as String?) ?? '',
      title: (gig['title'] as String?) ?? 'Escrow Agreement',
      clientName: (client['fullName'] as String?) ?? 'Campus Client',
      category: (gig['category'] as String?) ?? 'Escrow',
      description: (gig['description'] as String?) ?? '',
      totalAmount: amount,
      status: status,
      isBackedByDb: true,
      milestones: [
        EscrowMilestoneModel(
          id: '${json['id']}-m1',
          title: 'Escrow Funds Held ($status)',
          amount: half,
          isCompleted: true,
        ),
        EscrowMilestoneModel(
          id: '${json['id']}-m2',
          title: released ? 'Payment Released' : 'Final Deliverable Sign-off',
          amount: amount - half,
          isCompleted: released,
        ),
      ],
    );
  }

  /// Number of milestones in this contract currently marked as completed.
  int get completedMilestones => milestones.where((m) => m.isCompleted).length;

  /// Whether the contract is fully settled either by status or milestone completion.
  bool get isSettled =>
      status == 'COMPLETED' ||
      status == 'RELEASED' ||
      (milestones.isNotEmpty && completedMilestones == milestones.length);

  /// Fractional completion progress (`0.0` to `1.0`) across contract milestones.
  double get progress =>
      milestones.isEmpty ? 0 : completedMilestones / milestones.length;

  /// Returns a copy of this contract with updated `milestones` and/or `status`.
  EscrowContractModel copyWith({
    List<EscrowMilestoneModel>? milestones,
    String? status,
  }) {
    return EscrowContractModel(
      id: id,
      title: title,
      clientName: clientName,
      category: category,
      description: description,
      totalAmount: totalAmount,
      status: status ?? this.status,
      isBackedByDb: isBackedByDb,
      milestones: milestones ?? this.milestones,
    );
  }
}

/// Summary metrics displayed on freelance overview cards and escrow dashboards.
class FreelanceMetrics {
  final int totalEscrowVolume;
  final int releasedVolume;
  final int openGigsCount;
  final int settledContractsCount;

  /// Creates an immutable `FreelanceMetrics` snapshot.
  const FreelanceMetrics({
    required this.totalEscrowVolume,
    required this.releasedVolume,
    required this.openGigsCount,
    required this.settledContractsCount,
  });
}

/// Aggregates total escrow volume, released milestone payouts, open gigs, and
/// settled contract counts from the active `contracts` and `gigs` lists.
FreelanceMetrics computeFreelanceMetrics(
  List<EscrowContractModel> contracts,
  List<CampusGigModel> gigs,
) {
  int total = 0;
  int released = 0;
  int settled = 0;

  // Sum contract totals, count settled contracts, and accumulate completed milestone payouts.
  for (final contract in contracts) {
    total += contract.totalAmount;
    if (contract.isSettled) settled += 1;
    for (final ms in contract.milestones) {
      if (ms.isCompleted) released += ms.amount;
    }
  }

  return FreelanceMetrics(
    totalEscrowVolume: total,
    releasedVolume: released,
    openGigsCount: gigs.length,
    settledContractsCount: settled,
  );
}

/// Represents a structured project brief on the marketplace jobs board.
class MarketplaceJobModel {
  final String id;
  final String clientId;
  final String title;
  final String description;
  final String category;
  final String contractType;
  final String status;

  /// Minimum budget stored in minor currency units (paise).
  final int budgetMinMinor;

  /// Maximum budget stored in minor currency units (paise).
  final int budgetMaxMinor;
  final String currency;
  final String experienceLevel;
  final String visibilityScope;
  final String estimatedDuration;
  final String location;
  final List<String> requiredSkills;
  final int proposalCount;
  final int? matchScore;

  /// Creates an immutable `MarketplaceJobModel`.
  const MarketplaceJobModel({
    required this.id,
    this.clientId = '',
    required this.title,
    required this.description,
    required this.category,
    this.contractType = 'MILESTONE',
    this.status = 'OPEN',
    this.budgetMinMinor = 0,
    this.budgetMaxMinor = 0,
    this.currency = 'INR',
    this.experienceLevel = 'INTERMEDIATE',
    this.visibilityScope = 'GLOBAL',
    this.estimatedDuration = '2-4 weeks',
    this.location = 'Remote',
    this.requiredSkills = const [],
    this.proposalCount = 0,
    this.matchScore,
  });

  /// Minimum budget converted from minor units to rounded whole rupees.
  int get budgetMinRupees => (budgetMinMinor / 100).round();

  /// Maximum budget converted from minor units to rounded whole rupees.
  int get budgetMaxRupees => (budgetMaxMinor / 100).round();

  /// Deserializes a marketplace job item, resolving `clientId` from either
  /// top-level or nested `client` fields and reading optional match scoring.
  factory MarketplaceJobModel.fromJson(Map<String, dynamic> json) {
    final skillsRaw = json['requiredSkills'];
    final matchMap = json['match'];
    final clientMap = json['client'];
    // Support both flat `clientId` and populated `client.id` response shapes.
    final parsedClientId = (json['clientId'] as String?) ??
        (clientMap is Map<String, dynamic> ? (clientMap['id'] as String?) : null) ??
        '';
    return MarketplaceJobModel(
      id: (json['id'] as String?) ?? '',
      clientId: parsedClientId,
      title: (json['title'] as String?) ?? 'Untitled Project',
      description: (json['description'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'Fullstack',
      contractType: (json['contractType'] as String?) ?? 'MILESTONE',
      status: (json['status'] as String?) ?? 'OPEN',
      budgetMinMinor: (json['budgetMinMinor'] as num?)?.toInt() ?? 0,
      budgetMaxMinor: (json['budgetMaxMinor'] as num?)?.toInt() ?? 0,
      currency: (json['currency'] as String?) ?? 'INR',
      experienceLevel: (json['experienceLevel'] as String?) ?? 'INTERMEDIATE',
      visibilityScope: (json['visibilityScope'] as String?) ?? 'GLOBAL',
      estimatedDuration: (json['estimatedDuration'] as String?) ?? 'Flexible',
      location: (json['location'] as String?) ?? 'Remote',
      requiredSkills: skillsRaw is List
          ? skillsRaw.map((e) => e.toString()).toList()
          : const [],
      proposalCount: (json['proposalCount'] as num?)?.toInt() ?? 0,
      matchScore: matchMap is Map<String, dynamic>
          ? (matchMap['score'] as num?)?.toInt()
          : null,
    );
  }
}

/// Represents a proposal submitted for a `MarketplaceJobModel`, including
/// minor-unit bid details and optional match score breakdown.
class MarketplaceProposalModel {
  final String id;
  final String jobId;
  final String jobTitle;

  /// Proposed bid in minor currency units (paise).
  final int bidAmountMinor;
  final int deliveryDays;
  final String status;
  final String coverLetter;
  final String applicantName;
  final int? matchScore;
  final Map<String, num> matchBreakdown;

  /// Creates an immutable `MarketplaceProposalModel`.
  const MarketplaceProposalModel({
    required this.id,
    this.jobId = '',
    required this.jobTitle,
    required this.bidAmountMinor,
    required this.deliveryDays,
    required this.status,
    this.coverLetter = '',
    this.applicantName = 'Applicant',
    this.matchScore,
    this.matchBreakdown = const {},
  });

  /// Bid amount converted from minor units to rounded whole rupees.
  int get bidRupees => (bidAmountMinor / 100).round();

  /// Parses a marketplace proposal JSON payload, normalizing legacy `bidAmount`
  /// rupee values into minor units when `bidAmountMinor` is absent.
  factory MarketplaceProposalModel.fromJson(Map<String, dynamic> json) {
    final job = json['job'];
    final freelancer = json['freelancer'];
    final match = json['match'];
    // Prefer `bidAmountMinor`, falling back to legacy rupee `bidAmount * 100`.
    final legacyAmount = (json['bidAmount'] as num?)?.toInt() ?? 0;
    final minor = (json['bidAmountMinor'] as num?)?.toInt() ?? legacyAmount * 100;

    // Extract numeric sub-scores from the optional match breakdown map.
    final breakdown = <String, num>{};
    if (match is Map<String, dynamic> && match['breakdown'] is Map) {
      (match['breakdown'] as Map).forEach((k, v) {
        if (v is num) breakdown[k.toString()] = v;
      });
    }
    final resolvedJobId = (json['jobId'] as String?) ??
        (job is Map<String, dynamic> ? (job['id'] as String?) : null) ??
        '';
    return MarketplaceProposalModel(
      id: (json['id'] as String?) ?? '',
      jobId: resolvedJobId,
      jobTitle: job is Map<String, dynamic>
          ? (job['title'] as String?) ?? 'Project Proposal'
          : 'Project Proposal',
      bidAmountMinor: minor,
      deliveryDays: (json['deliveryDays'] as num?)?.toInt() ?? 7,
      status: (json['status'] as String?) ?? 'SUBMITTED',
      coverLetter: (json['coverLetter'] as String?) ?? '',
      applicantName: freelancer is Map<String, dynamic>
          ? (freelancer['fullName'] as String?) ?? 'Applicant'
          : 'Applicant',
      matchScore: match is Map<String, dynamic>
          ? (match['score'] as num?)?.toInt()
          : null,
      matchBreakdown: breakdown,
    );
  }
}

/// Summarizes a freelancer's ledger balance, payout counts, and linked beneficiary account.
class FinanceBalanceSummary {
  final int availableBalanceMinor;
  final int withdrawnTotalMinor;
  final String currency;
  final int payoutCount;
  final int invoiceCount;
  final int providerAccountCount;
  final String? primaryProviderAccountId;

  /// Creates an immutable `FinanceBalanceSummary`.
  const FinanceBalanceSummary({
    this.availableBalanceMinor = 0,
    this.withdrawnTotalMinor = 0,
    this.currency = 'INR',
    this.payoutCount = 0,
    this.invoiceCount = 0,
    this.providerAccountCount = 0,
    this.primaryProviderAccountId,
  });

  /// Available balance in whole rupees (integer division from minor units).
  int get availableRupees => availableBalanceMinor ~/ 100;

  /// Cumulative withdrawn balance in whole rupees (integer division from minor units).
  int get withdrawnRupees => withdrawnTotalMinor ~/ 100;

  /// Parses the `/finance/overview` response into wallet totals and account metadata.
  factory FinanceBalanceSummary.fromOverviewJson(Map<String, dynamic> json) {
    final balances = (json['balances'] as Map<String, dynamic>?) ?? const {};
    final payouts = json['payouts'];
    final invoices = json['invoices'];
    final accounts = json['providerAccounts'];
    // Select the first linked provider account as the default withdrawal target.
    String? firstAccountId;
    if (accounts is List && accounts.isNotEmpty && accounts.first is Map<String, dynamic>) {
      firstAccountId = (accounts.first as Map<String, dynamic>)['id'] as String?;
    }
    return FinanceBalanceSummary(
      availableBalanceMinor:
          (balances['availableBalanceMinor'] as num?)?.toInt() ?? 0,
      withdrawnTotalMinor:
          (balances['withdrawnTotalMinor'] as num?)?.toInt() ?? 0,
      currency: (balances['currency'] as String?) ?? 'INR',
      payoutCount: payouts is List ? payouts.length : 0,
      invoiceCount: invoices is List ? invoices.length : 0,
      providerAccountCount: accounts is List ? accounts.length : 0,
      primaryProviderAccountId: firstAccountId,
    );
  }
}

/// Represents a public freelancer profile shown in talent discovery and saved shortlists.
class PublicTalentModel {
  final String id;
  final String userId;
  final String fullName;
  final String username;
  final String headline;
  final String bio;
  final int hourlyRateMinor;
  final String currency;
  final String availability;
  final String experienceLevel;
  final String kycStatus;
  final List<String> skills;
  final int completedJobs;
  final double averageRating;
  final String? universityName;
  final String? savedNote;

  /// Creates an immutable `PublicTalentModel`.
  const PublicTalentModel({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.username,
    required this.headline,
    this.bio = '',
    this.hourlyRateMinor = 0,
    this.currency = 'INR',
    this.availability = 'AVAILABLE',
    this.experienceLevel = 'INTERMEDIATE',
    this.kycStatus = 'PENDING',
    this.skills = const [],
    this.completedJobs = 0,
    this.averageRating = 0,
    this.universityName,
    this.savedNote,
  });

  /// Hourly rate in whole rupees (integer division from minor units).
  int get hourlyRupees => hourlyRateMinor ~/ 100;

  /// Parses either a public talent directory entry or a saved shortlist entry.
  factory PublicTalentModel.fromJson(Map<String, dynamic> json) {
    final user = (json['user'] as Map<String, dynamic>?) ?? const {};
    final uni = user['university'];
    final skillsRaw = json['skills'];
    // Saved talent payloads may return `savedId` and nested `user.id` instead of `id`/`userId`.
    return PublicTalentModel(
      id: (json['id'] as String?) ?? (json['savedId'] as String?) ?? '',
      userId: (json['userId'] as String?) ?? (user['id'] as String?) ?? '',
      fullName: (user['fullName'] as String?) ?? 'Verified Specialist',
      username: (user['username'] as String?) ?? 'specialist',
      headline: (json['headline'] as String?) ?? 'Specialist',
      bio: (json['bio'] as String?) ?? '',
      hourlyRateMinor: (json['hourlyRateMinor'] as num?)?.toInt() ?? 0,
      currency: (json['currency'] as String?) ?? 'INR',
      availability: (json['availability'] as String?) ?? 'AVAILABLE',
      experienceLevel: (json['experienceLevel'] as String?) ?? 'INTERMEDIATE',
      kycStatus: (json['kycStatus'] as String?) ?? 'PENDING',
      skills: skillsRaw is List
          ? skillsRaw.map((e) => e.toString()).toList()
          : const [],
      completedJobs: (json['completedJobs'] as num?)?.toInt() ?? 0,
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0.0,
      universityName: uni is Map<String, dynamic> ? uni['name'] as String? : null,
      savedNote: json['note'] as String?,
    );
  }
}

/// Holds client-side and freelancer-side analytics metrics plus monthly trend data.
class RoleAnalyticsModel {
  final int jobsPosted;
  final int openJobs;
  final int proposalsReceived;
  final int clientHiredCount;
  final int clientConversionPct;
  final int totalSpentMinor;
  final int escrowHeldMinor;
  final int proposalsSent;
  final int acceptedProposals;
  final int winRatePct;
  final int totalEarnedMinor;
  final int loggedMinutes;
  final double averageRating;
  final int totalReviewsReceived;
  final Map<String, int> clientMilestoneBreakdown;
  final Map<String, int> freelancerMilestoneBreakdown;
  final List<Map<String, dynamic>> monthlySeries;

  /// Creates an immutable `RoleAnalyticsModel` with zeroed defaults.
  const RoleAnalyticsModel({
    this.jobsPosted = 0,
    this.openJobs = 0,
    this.proposalsReceived = 0,
    this.clientHiredCount = 0,
    this.clientConversionPct = 0,
    this.totalSpentMinor = 0,
    this.escrowHeldMinor = 0,
    this.proposalsSent = 0,
    this.acceptedProposals = 0,
    this.winRatePct = 0,
    this.totalEarnedMinor = 0,
    this.loggedMinutes = 0,
    this.averageRating = 0,
    this.totalReviewsReceived = 0,
    this.clientMilestoneBreakdown = const {},
    this.freelancerMilestoneBreakdown = const {},
    this.monthlySeries = const [],
  });

  /// Parses nested `client`, `freelancer`, and `monthlySeries` analytics payloads.
  factory RoleAnalyticsModel.fromJson(Map<String, dynamic> json) {
    final c = (json['client'] as Map<String, dynamic>?) ?? const {};
    final f = (json['freelancer'] as Map<String, dynamic>?) ?? const {};

    // Normalizes milestone count breakdowns across funded, submitted, settled, and pending buckets.
    Map<String, int> parseBreakdown(dynamic raw) {
      if (raw is! Map) return const {};
      return {
        'funded': (raw['funded'] as num?)?.toInt() ?? 0,
        'submitted': (raw['submitted'] as num?)?.toInt() ?? 0,
        'settled': (raw['settled'] as num?)?.toInt() ?? 0,
        'pending': (raw['pending'] as num?)?.toInt() ?? 0,
      };
    }

    // Copy each dynamic map into a typed `Map<String, dynamic>` for chart widgets.
    final rawSeries = json['monthlySeries'] is List
        ? (json['monthlySeries'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : const <Map<String, dynamic>>[];

    return RoleAnalyticsModel(
      jobsPosted: (c['jobsPosted'] as num?)?.toInt() ?? 0,
      openJobs: (c['openJobs'] as num?)?.toInt() ?? 0,
      proposalsReceived: (c['proposalsReceived'] as num?)?.toInt() ?? 0,
      clientHiredCount: (c['hiredContractsCount'] as num?)?.toInt() ?? 0,
      clientConversionPct: (c['conversionRatePct'] as num?)?.toInt() ?? 0,
      totalSpentMinor: (c['totalSpentMinor'] as num?)?.toInt() ?? 0,
      escrowHeldMinor: (c['escrowHeldMinor'] as num?)?.toInt() ?? 0,
      proposalsSent: (f['proposalsSent'] as num?)?.toInt() ?? 0,
      acceptedProposals: (f['acceptedProposals'] as num?)?.toInt() ?? 0,
      winRatePct: (f['winRatePct'] as num?)?.toInt() ?? 0,
      totalEarnedMinor: (f['totalEarnedMinor'] as num?)?.toInt() ?? 0,
      loggedMinutes: (f['loggedMinutes'] as num?)?.toInt() ?? 0,
      averageRating: (f['averageRating'] as num?)?.toDouble() ?? 0.0,
      totalReviewsReceived: (f['totalReviewsReceived'] as num?)?.toInt() ?? 0,
      clientMilestoneBreakdown: parseBreakdown(c['milestoneBreakdown']),
      freelancerMilestoneBreakdown: parseBreakdown(f['milestoneBreakdown']),
      monthlySeries: rawSeries,
    );
  }
}
