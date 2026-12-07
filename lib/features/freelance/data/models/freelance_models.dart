class GigProposalModel {
  final String id;
  final int bidAmount;
  final String coverLetter;
  final int deliveryDays;
  final String freelancerId;
  final String freelancerName;

  const GigProposalModel({
    required this.id,
    required this.bidAmount,
    required this.coverLetter,
    this.deliveryDays = 7,
    this.freelancerId = '',
    this.freelancerName = 'Student Peer',
  });

  factory GigProposalModel.fromJson(Map<String, dynamic> json) {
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

class CampusGigModel {
  final String id;
  final String title;
  final String description;
  final int budget;
  final String category;
  final String status;
  final String clientId;
  final String clientName;
  final int proposalCount;
  final List<GigProposalModel> proposals;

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

  factory CampusGigModel.fromJson(Map<String, dynamic> json) {
    final clientMap = json['client'];
    final clientName = clientMap is Map<String, dynamic>
        ? (clientMap['fullName'] as String?) ?? 'Campus Peer'
        : 'Campus Peer';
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

class ContractTaskModel {
  final String id;
  final String title;
  final String status;
  final String priority;

  const ContractTaskModel({
    required this.id,
    required this.title,
    this.status = 'TODO',
    this.priority = 'MEDIUM',
  });

  factory ContractTaskModel.fromJson(Map<String, dynamic> json) =>
      ContractTaskModel(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Task',
        status: (json['status'] as String?) ?? 'TODO',
        priority: (json['priority'] as String?) ?? 'MEDIUM',
      );
}

class ContractTimeEntryModel {
  final String id;
  final int durationMinutes;
  final String note;
  final bool isBillable;
  final String startedAt;

  const ContractTimeEntryModel({
    required this.id,
    required this.durationMinutes,
    this.note = '',
    this.isBillable = true,
    this.startedAt = '',
  });

  factory ContractTimeEntryModel.fromJson(Map<String, dynamic> json) =>
      ContractTimeEntryModel(
        id: (json['id'] as String?) ?? '',
        durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
        note: (json['note'] as String?) ?? '',
        isBillable: json['isBillable'] as bool? ?? true,
        startedAt: (json['startedAt'] as String?) ?? '',
      );
}

class EscrowMilestoneModel {
  final String id;
  final String title;
  final int amount;
  final String status;
  final bool isCompleted;
  final List<Map<String, dynamic>> deliverables;

  const EscrowMilestoneModel({
    required this.id,
    required this.title,
    required this.amount,
    this.status = 'CREATED',
    this.isCompleted = false,
    this.deliverables = const [],
  });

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

class EscrowContractModel {
  final String id;
  final String title;
  final String? clientId;
  final String? freelancerId;
  final String clientName;
  final String freelancerName;
  final String category;
  final String description;
  final int totalAmount;
  final String status; // 'FUNDS_HELD' | 'RELEASED' | 'REFUNDED' | 'ACTIVE' | 'COMPLETED'
  final bool isBackedByDb;
  final String? chatChannelId;
  final List<EscrowMilestoneModel> milestones;
  final List<ContractTaskModel> tasks;
  final List<ContractTimeEntryModel> timeEntries;
  final List<Map<String, dynamic>> disputes;
  final List<Map<String, dynamic>> reviews;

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

  factory EscrowContractModel.fromApiContract(Map<String, dynamic> json) {
    final rawMilestones = json['milestones'];
    if (rawMilestones is List) {
      final clientMap = (json['client'] as Map<String, dynamic>?) ?? const {};
      final freelancerMap =
          (json['freelancer'] as Map<String, dynamic>?) ?? const {};
      final status = (json['status'] as String?) ?? 'ACTIVE';
      final agreedMinor = (json['agreedPriceMinor'] as num?)?.toInt() ?? 0;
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

  int get completedMilestones => milestones.where((m) => m.isCompleted).length;

  bool get isSettled =>
      status == 'COMPLETED' ||
      status == 'RELEASED' ||
      (milestones.isNotEmpty && completedMilestones == milestones.length);

  double get progress =>
      milestones.isEmpty ? 0 : completedMilestones / milestones.length;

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

class FreelanceMetrics {
  final int totalEscrowVolume;
  final int releasedVolume;
  final int openGigsCount;
  final int settledContractsCount;

  const FreelanceMetrics({
    required this.totalEscrowVolume,
    required this.releasedVolume,
    required this.openGigsCount,
    required this.settledContractsCount,
  });
}

FreelanceMetrics computeFreelanceMetrics(
  List<EscrowContractModel> contracts,
  List<CampusGigModel> gigs,
) {
  int total = 0;
  int released = 0;
  int settled = 0;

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

class MarketplaceJobModel {
  final String id;
  final String clientId;
  final String title;
  final String description;
  final String category;
  final String contractType;
  final String status;
  final int budgetMinMinor;
  final int budgetMaxMinor;
  final String currency;
  final String experienceLevel;
  final String visibilityScope;
  final String estimatedDuration;
  final String location;
  final List<String> requiredSkills;
  final int proposalCount;
  final int? matchScore;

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

  int get budgetMinRupees => (budgetMinMinor / 100).round();
  int get budgetMaxRupees => (budgetMaxMinor / 100).round();

  factory MarketplaceJobModel.fromJson(Map<String, dynamic> json) {
    final skillsRaw = json['requiredSkills'];
    final matchMap = json['match'];
    final clientMap = json['client'];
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

class MarketplaceProposalModel {
  final String id;
  final String jobId;
  final String jobTitle;
  final int bidAmountMinor;
  final int deliveryDays;
  final String status;
  final String coverLetter;
  final String applicantName;
  final int? matchScore;
  final Map<String, num> matchBreakdown;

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

  int get bidRupees => (bidAmountMinor / 100).round();

  factory MarketplaceProposalModel.fromJson(Map<String, dynamic> json) {
    final job = json['job'];
    final freelancer = json['freelancer'];
    final match = json['match'];
    final legacyAmount = (json['bidAmount'] as num?)?.toInt() ?? 0;
    final minor = (json['bidAmountMinor'] as num?)?.toInt() ?? legacyAmount * 100;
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

class FinanceBalanceSummary {
  final int availableBalanceMinor;
  final int withdrawnTotalMinor;
  final String currency;
  final int payoutCount;
  final int invoiceCount;
  final int providerAccountCount;
  final String? primaryProviderAccountId;

  const FinanceBalanceSummary({
    this.availableBalanceMinor = 0,
    this.withdrawnTotalMinor = 0,
    this.currency = 'INR',
    this.payoutCount = 0,
    this.invoiceCount = 0,
    this.providerAccountCount = 0,
    this.primaryProviderAccountId,
  });

  int get availableRupees => availableBalanceMinor ~/ 100;
  int get withdrawnRupees => withdrawnTotalMinor ~/ 100;

  factory FinanceBalanceSummary.fromOverviewJson(Map<String, dynamic> json) {
    final balances = (json['balances'] as Map<String, dynamic>?) ?? const {};
    final payouts = json['payouts'];
    final invoices = json['invoices'];
    final accounts = json['providerAccounts'];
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

  int get hourlyRupees => hourlyRateMinor ~/ 100;

  factory PublicTalentModel.fromJson(Map<String, dynamic> json) {
    final user = (json['user'] as Map<String, dynamic>?) ?? const {};
    final uni = user['university'];
    final skillsRaw = json['skills'];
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

  factory RoleAnalyticsModel.fromJson(Map<String, dynamic> json) {
    final c = (json['client'] as Map<String, dynamic>?) ?? const {};
    final f = (json['freelancer'] as Map<String, dynamic>?) ?? const {};
    Map<String, int> parseBreakdown(dynamic raw) {
      if (raw is! Map) return const {};
      return {
        'funded': (raw['funded'] as num?)?.toInt() ?? 0,
        'submitted': (raw['submitted'] as num?)?.toInt() ?? 0,
        'settled': (raw['settled'] as num?)?.toInt() ?? 0,
        'pending': (raw['pending'] as num?)?.toInt() ?? 0,
      };
    }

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
