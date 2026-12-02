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

class EscrowMilestoneModel {
  final String id;
  final String title;
  final int amount;
  final String status;
  final bool isCompleted;

  const EscrowMilestoneModel({
    required this.id,
    required this.title,
    required this.amount,
    this.status = 'CREATED',
    this.isCompleted = false,
  });

  EscrowMilestoneModel copyWith({bool? isCompleted, String? status}) {
    return EscrowMilestoneModel(
      id: id,
      title: title,
      amount: amount,
      status: status ?? this.status,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

class EscrowContractModel {
  final String id;
  final String title;
  final String clientName;
  final String category;
  final String description;
  final int totalAmount;
  final String status; // 'FUNDS_HELD' | 'RELEASED' | 'REFUNDED'
  final bool isBackedByDb;
  final List<EscrowMilestoneModel> milestones;

  const EscrowContractModel({
    required this.id,
    required this.title,
    required this.clientName,
    required this.category,
    required this.description,
    required this.totalAmount,
    this.status = 'FUNDS_HELD',
    this.isBackedByDb = false,
    required this.milestones,
  });

  factory EscrowContractModel.fromApiContract(Map<String, dynamic> json) {
    final rawMilestones = json['milestones'];
    if (rawMilestones is List) {
      final clientMap = (json['client'] as Map<String, dynamic>?) ?? const {};
      final status = (json['status'] as String?) ?? 'ACTIVE';
      final agreedMinor = (json['agreedPriceMinor'] as num?)?.toInt() ?? 0;
      final parsedMs = rawMilestones.whereType<Map<String, dynamic>>().map((ms) {
        final msStatus = (ms['status'] as String?) ?? 'CREATED';
        final amountMinor = (ms['amountMinor'] as num?)?.toInt() ?? 0;
        return EscrowMilestoneModel(
          id: (ms['id'] as String?) ?? '',
          title: (ms['title'] as String?) ?? 'Milestone',
          amount: amountMinor ~/ 100,
          status: msStatus,
          isCompleted: msStatus == 'SETTLED',
        );
      }).toList();

      return EscrowContractModel(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Marketplace Contract',
        clientName: (clientMap['fullName'] as String?) ?? 'Client',
        category: (json['contractType'] as String?) ?? 'MILESTONE',
        description: (json['terms'] as String?) ?? 'Milestone-protected agreement.',
        totalAmount: (agreedMinor / 100).round(),
        status: status,
        isBackedByDb: true,
        milestones: parsedMs,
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
  final String title;
  final String description;
  final String category;
  final String contractType;
  final int budgetMinMinor;
  final int budgetMaxMinor;
  final String currency;
  final String experienceLevel;
  final String visibilityScope;
  final List<String> requiredSkills;
  final int proposalCount;
  final int? matchScore;

  const MarketplaceJobModel({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    this.contractType = 'MILESTONE',
    this.budgetMinMinor = 0,
    this.budgetMaxMinor = 0,
    this.currency = 'INR',
    this.experienceLevel = 'INTERMEDIATE',
    this.visibilityScope = 'GLOBAL',
    this.requiredSkills = const [],
    this.proposalCount = 0,
    this.matchScore,
  });

  int get budgetMinRupees => (budgetMinMinor / 100).round();
  int get budgetMaxRupees => (budgetMaxMinor / 100).round();

  factory MarketplaceJobModel.fromJson(Map<String, dynamic> json) {
    final skillsRaw = json['requiredSkills'];
    final matchMap = json['match'];
    return MarketplaceJobModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Untitled Project',
      description: (json['description'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'Fullstack',
      contractType: (json['contractType'] as String?) ?? 'MILESTONE',
      budgetMinMinor: (json['budgetMinMinor'] as num?)?.toInt() ?? 0,
      budgetMaxMinor: (json['budgetMaxMinor'] as num?)?.toInt() ?? 0,
      currency: (json['currency'] as String?) ?? 'INR',
      experienceLevel: (json['experienceLevel'] as String?) ?? 'INTERMEDIATE',
      visibilityScope: (json['visibilityScope'] as String?) ?? 'GLOBAL',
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
  final String jobTitle;
  final int bidAmountMinor;
  final int deliveryDays;
  final String status;

  const MarketplaceProposalModel({
    required this.id,
    required this.jobTitle,
    required this.bidAmountMinor,
    required this.deliveryDays,
    required this.status,
  });

  int get bidRupees => (bidAmountMinor / 100).round();

  factory MarketplaceProposalModel.fromJson(Map<String, dynamic> json) {
    final job = json['job'];
    final legacyAmount = (json['bidAmount'] as num?)?.toInt() ?? 0;
    final minor = (json['bidAmountMinor'] as num?)?.toInt() ?? legacyAmount * 100;
    return MarketplaceProposalModel(
      id: (json['id'] as String?) ?? '',
      jobTitle: job is Map<String, dynamic>
          ? (job['title'] as String?) ?? 'Project Proposal'
          : 'Project Proposal',
      bidAmountMinor: minor,
      deliveryDays: (json['deliveryDays'] as num?)?.toInt() ?? 7,
      status: (json['status'] as String?) ?? 'SUBMITTED',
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
