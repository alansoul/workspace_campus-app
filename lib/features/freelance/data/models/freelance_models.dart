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
  final bool isCompleted;

  const EscrowMilestoneModel({
    required this.id,
    required this.title,
    required this.amount,
    this.isCompleted = false,
  });

  EscrowMilestoneModel copyWith({bool? isCompleted}) {
    return EscrowMilestoneModel(
      id: id,
      title: title,
      amount: amount,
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
