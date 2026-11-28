class CampusGigModel {
  final String id;
  final String title;
  final String description;
  final int budget;
  final String category;
  final String status;
  final String clientName;
  final int proposalCount;

  const CampusGigModel({
    required this.id,
    required this.title,
    required this.description,
    required this.budget,
    required this.category,
    this.status = 'OPEN',
    this.clientName = 'Campus Peer',
    this.proposalCount = 0,
  });

  factory CampusGigModel.fromJson(Map<String, dynamic> json) {
    final clientMap = json['client'];
    final clientName = clientMap is Map<String, dynamic>
        ? (clientMap['fullName'] as String?) ?? 'Campus Peer'
        : 'Campus Peer';
    final proposals = json['proposals'];
    return CampusGigModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Untitled Gig',
      description: (json['description'] as String?) ?? '',
      budget: (json['budget'] as num?)?.toInt() ?? 0,
      category: (json['category'] as String?) ?? 'Fullstack',
      status: (json['status'] as String?) ?? 'OPEN',
      clientName: clientName,
      proposalCount: proposals is List ? proposals.length : 0,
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
  final List<EscrowMilestoneModel> milestones;

  const EscrowContractModel({
    required this.id,
    required this.title,
    required this.clientName,
    required this.category,
    required this.description,
    required this.totalAmount,
    required this.milestones,
  });

  int get completedMilestones => milestones.where((m) => m.isCompleted).length;

  bool get isSettled =>
      milestones.isNotEmpty && completedMilestones == milestones.length;

  double get progress =>
      milestones.isEmpty ? 0 : completedMilestones / milestones.length;

  EscrowContractModel copyWith({List<EscrowMilestoneModel>? milestones}) {
    return EscrowContractModel(
      id: id,
      title: title,
      clientName: clientName,
      category: category,
      description: description,
      totalAmount: totalAmount,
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
