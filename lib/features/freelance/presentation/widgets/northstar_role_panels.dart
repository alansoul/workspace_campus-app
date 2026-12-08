import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/interactive_spline_chart.dart';
import '../../data/models/freelance_models.dart';
import '../../data/services/freelance_service.dart';
import '../screens/freelancer_profile_editor_screen.dart';
import '../screens/public_freelancer_profile_screen.dart';
import 'northstar_modal_sheet.dart';

void showNorthstarSnack(BuildContext context, String msg) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

class NorthstarClientPanel extends ConsumerStatefulWidget {
  const NorthstarClientPanel({
    super.key,
    required this.onPostJobPressed,
    required this.onContractCreated,
  });

  final VoidCallback onPostJobPressed;
  final VoidCallback onContractCreated;

  @override
  ConsumerState<NorthstarClientPanel> createState() =>
      _NorthstarClientPanelState();
}

class _NorthstarClientPanelState extends ConsumerState<NorthstarClientPanel> {
  final _companyCtrl = TextEditingController();
  final _industryCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  bool _hydratedProfile = false;

  @override
  void dispose() {
    _companyCtrl.dispose();
    _industryCtrl.dispose();
    _websiteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(freelanceServiceProvider);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final cp = service.clientProfile;
    if (!_hydratedProfile && cp != null) {
      _hydratedProfile = true;
      _companyCtrl.text = (cp['companyName'] as String?) ?? '';
      _industryCtrl.text = (cp['industry'] as String?) ?? '';
      _websiteCtrl.text = (cp['website'] as String?) ?? '';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Client Profile Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Client Company Profile',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: widget.onPostJobPressed,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Post Brief'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _companyCtrl,
                decoration: const InputDecoration(
                  isDense: true,
                  labelText: 'Company or Studio Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _industryCtrl,
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Industry',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _websiteCtrl,
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Website URL',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () async {
                  if (_companyCtrl.text.trim().length < 2) {
                    showNorthstarSnack(context, 'Enter your company name.');
                    return;
                  }
                  final err = await service.upsertClientProfile(
                    companyName: _companyCtrl.text,
                    industry: _industryCtrl.text,
                    website: _websiteCtrl.text,
                  );
                  if (context.mounted) {
                    showNorthstarSnack(
                      context,
                      err ?? 'Client company profile saved.',
                    );
                  }
                },
                child: const Text('Save Client Profile'),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        Text(
          'My Posted Projects (${service.myJobs.length})',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: textMain,
          ),
        ),
        const SizedBox(height: 8),
        if (service.myJobs.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Text(
              'Post your first marketplace brief to start reviewing ranked proposals.',
              style: TextStyle(color: textMuted, fontSize: 12.5),
            ),
          )
        else
          ...service.myJobs.map((job) {
            final selected = service.selectedJobId == job.id;
            return InkWell(
              onTap: () => service.fetchJobProposals(job.id),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: selected ? AppColors.pastelPeriwinkle(context) : card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selected ? AppColors.primary : border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            job.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textMain,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: card,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            job.status,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₹${job.budgetMinRupees}–₹${job.budgetMaxRupees} · ${job.proposalCount} proposals · ${job.visibilityScope}',
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (job.status == 'OPEN')
                          OutlinedButton(
                            onPressed: () async {
                              final err = await service.updateJobStatus(
                                job.id,
                                'DRAFT',
                              );
                              if (context.mounted) {
                                showNorthstarSnack(
                                  context,
                                  err ?? 'Job paused to Draft.',
                                );
                              }
                            },
                            child: const Text(
                              'Pause',
                              style: TextStyle(fontSize: 11),
                            ),
                          )
                        else if (job.status != 'COMPLETED')
                          OutlinedButton(
                            onPressed: () async {
                              final err = await service.updateJobStatus(
                                job.id,
                                'OPEN',
                              );
                              if (context.mounted) {
                                showNorthstarSnack(
                                  context,
                                  err ?? 'Job reopened live.',
                                );
                              }
                            },
                            child: const Text(
                              'Reopen',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        if (job.status != 'COMPLETED' &&
                            job.status != 'CANCELLED')
                          OutlinedButton(
                            onPressed: () async {
                              final err = await service.updateJobStatus(
                                job.id,
                                'COMPLETED',
                              );
                              if (context.mounted) {
                                showNorthstarSnack(
                                  context,
                                  err ?? 'Marked Completed.',
                                );
                              }
                            },
                            child: const Text(
                              'Complete',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

        if (service.selectedJobProposals.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Ranked Applicants (${service.selectedJobProposals.length})',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: textMain,
            ),
          ),
          const SizedBox(height: 8),
          ...service.selectedJobProposals.map((prop) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          prop.applicantName,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: textMain,
                          ),
                        ),
                      ),
                      if (prop.matchScore != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD1FAE5),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${prop.matchScore}% match',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF047857),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '₹${prop.bidRupees} · ${prop.deliveryDays} days · ${prop.status}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  if (prop.coverLetter.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      prop.coverLetter,
                      style: TextStyle(fontSize: 12, color: textMuted),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (prop.status != 'ACCEPTED' && prop.status != 'DECLINED')
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (prop.status != 'SHORTLISTED')
                          OutlinedButton(
                            onPressed: () async {
                              final err = await service.updateProposalStatus(
                                prop.id,
                                'SHORTLISTED',
                              );
                              if (context.mounted) {
                                showNorthstarSnack(
                                  context,
                                  err ?? 'Applicant shortlisted.',
                                );
                              }
                            },
                            child: const Text('Shortlist'),
                          ),
                        OutlinedButton(
                          onPressed: () async {
                            final err = await service.updateProposalStatus(
                              prop.id,
                              'DECLINED',
                            );
                            if (context.mounted) {
                              showNorthstarSnack(
                                context,
                                err ?? 'Applicant declined.',
                              );
                            }
                          },
                          child: const Text('Decline'),
                        ),
                        FilledButton(
                          onPressed: () async {
                            final err = await service.acceptJobProposal(
                              prop.id,
                            );
                            if (context.mounted) {
                              showNorthstarSnack(
                                context,
                                err ?? 'Hired! Escrow contract & workroom created.',
                              );
                              if (err == null) widget.onContractCreated();
                            }
                          },
                          child: const Text('Hire & Open Contract'),
                        ),
                      ],
                    ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}

class NorthstarTalentPanel extends ConsumerStatefulWidget {
  const NorthstarTalentPanel({super.key});

  @override
  ConsumerState<NorthstarTalentPanel> createState() =>
      _NorthstarTalentPanelState();
}

class _NorthstarTalentPanelState extends ConsumerState<NorthstarTalentPanel> {
  final _searchCtrl = TextEditingController();
  bool _savedOnly = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openTalentDetail(PublicTalentModel person, FreelanceService service) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      person.fullName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '₹${person.hourlyRupees}/hr',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${person.headline} · ${person.experienceLevel} · ${person.averageRating.toStringAsFixed(1)} ★ (${person.completedJobs} jobs)',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textMuted(context),
                ),
              ),
              if (person.bio.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(person.bio, style: const TextStyle(fontSize: 13)),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: person.skills
                    .map(
                      (s) => Chip(
                        label: Text(s, style: const TextStyle(fontSize: 11)),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PublicFreelancerProfileScreen(
                              slugOrUserId: person.userId,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.person_search_outlined, size: 17),
                      label: const Text('Full Portfolio'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final err = await service.toggleSaveTalent(
                          person.userId,
                        );
                        if (mounted) {
                          showNorthstarSnack(
                            context,
                            err ?? 'Shortlist updated cleanly.',
                          );
                        }
                      },
                      icon: Icon(
                        service.savedTalentUserIds.contains(person.userId)
                            ? Icons.bookmark_remove_rounded
                            : Icons.bookmark_add_rounded,
                      ),
                      label: Text(
                        service.savedTalentUserIds.contains(person.userId)
                            ? 'Saved'
                            : 'Save Talent',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(freelanceServiceProvider);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final list = _savedOnly ? service.savedTalent : service.publicTalent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ChoiceChip(
              label: Text('Find Talent (${service.publicTalent.length})'),
              selected: !_savedOnly,
              onSelected: (_) => setState(() => _savedOnly = false),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text('Saved Shortlist (${service.savedTalent.length})'),
              selected: _savedOnly,
              onSelected: (_) => setState(() => _savedOnly = true),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (!_savedOnly) ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onSubmitted: (v) => service.fetchPublicTalent(search: v),
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search_rounded, size: 18),
                    hintText: 'Filter verified talent by skill or name...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: () =>
                    service.fetchPublicTalent(search: _searchCtrl.text),
                child: const Text('Search'),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (list.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Text(
              _savedOnly
                  ? 'No specialists bookmarked yet. Save top talent from Find Talent.'
                  : 'No public specialist profiles matched that search.',
              style: TextStyle(color: textMuted, fontSize: 12.5),
            ),
          )
        else
          ...list.map((person) {
            final isSaved = service.savedTalentUserIds.contains(person.userId);
            return InkWell(
              onTap: () => _openTalentDetail(person, service),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                person.fullName,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: textMain,
                                ),
                              ),
                              Text(
                                person.headline,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: isSaved ? 'Saved' : 'Save Specialist',
                          onPressed: () async {
                            final err = await service.toggleSaveTalent(
                              person.userId,
                            );
                            if (context.mounted) {
                              showNorthstarSnack(
                                context,
                                err ?? 'Shortlist updated.',
                              );
                            }
                          },
                          icon: Icon(
                            isSaved
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: isSaved ? AppColors.primary : textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: person.skills
                          .take(5)
                          .map(
                            (s) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.pastelSky(context),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                s,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: textMain,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '₹${person.hourlyRupees}/hr · ${person.completedJobs} completed · ${person.averageRating.toStringAsFixed(1)} ★',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class NorthstarAgencyPanel extends ConsumerStatefulWidget {
  const NorthstarAgencyPanel({super.key});

  @override
  ConsumerState<NorthstarAgencyPanel> createState() =>
      _NorthstarAgencyPanelState();
}

class _NorthstarAgencyPanelState extends ConsumerState<NorthstarAgencyPanel> {
  final _inviteEmailCtrl = TextEditingController();
  final _revShareCtrl = TextEditingController(text: '2000');
  String _inviteRole = 'MEMBER';
  String? _selectedOrgId;

  @override
  void dispose() {
    _inviteEmailCtrl.dispose();
    _revShareCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCreateOrgDialog(FreelanceService service) async {
    final nameCtrl = TextEditingController();
    final slugCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => NorthstarModalCard(
        title: 'Launch Agency Studio',
        subtitle:
            'Create a shared team workspace for multi-specialist projects.',
        icon: Icons.groups_rounded,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Agency Name',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: slugCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Slug (e.g. northstar-labs)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: northstarFieldDecoration(ctx, labelText: 'Focus'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().length < 2 ||
                  slugCtrl.text.trim().length < 2) {
                showNorthstarSnack(
                  context,
                  'Enter valid agency name and slug.',
                );
                return;
              }
              Navigator.pop(ctx);
              final err = await service.createOrganization(
                name: nameCtrl.text,
                slug: slugCtrl.text,
                description: descCtrl.text,
              );
              if (mounted) {
                showNorthstarSnack(
                  context,
                  err ?? 'Agency studio launched cleanly.',
                );
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    slugCtrl.dispose();
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(freelanceServiceProvider);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final orgs = service.organizations;
    if (_selectedOrgId == null && orgs.isNotEmpty) {
      _selectedOrgId = orgs.first['id']?.toString();
      if (_selectedOrgId != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => service.fetchOrganizationOverview(_selectedOrgId!),
        );
      }
    }

    final activeOrg = orgs
        .where((o) => o['id']?.toString() == _selectedOrgId)
        .firstOrNull;
    final detailOrg =
        (service.selectedOrgDetail?['organization'] as Map<String, dynamic>?) ??
        activeOrg;
    final members = (detailOrg?['members'] is List)
        ? (detailOrg!['members'] as List)
              .whereType<Map<String, dynamic>>()
              .toList()
        : const <Map<String, dynamic>>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Agency & Studio Organizations (${orgs.length})',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: textMain,
                ),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _openCreateOrgDialog(service),
              icon: const Icon(Icons.add_business_rounded, size: 16),
              label: const Text('New Studio'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (orgs.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Text(
              'Launch an Agency Studio to collaborate on team milestones and automate revenue-share payouts.',
              style: TextStyle(color: textMuted, fontSize: 12.5),
            ),
          )
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: orgs.map((org) {
                final oid = org['id']?.toString() ?? '';
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(org['name']?.toString() ?? 'Studio'),
                    selected: oid == _selectedOrgId,
                    onSelected: (_) {
                      setState(() => _selectedOrgId = oid);
                      service.fetchOrganizationOverview(oid);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  detailOrg?['name']?.toString() ?? 'Studio',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textMain,
                  ),
                ),
                Text(
                  '@${detailOrg?['slug'] ?? 'studio'} · ${members.length} members',
                  style: TextStyle(fontSize: 12, color: textMuted),
                ),
                const SizedBox(height: 12),
                Text(
                  'Invite Collaborator with Revenue Share (BPS)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: textMain,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _inviteEmailCtrl,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Member email',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _revShareCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'BPS (2000=20%)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    DropdownButton<String>(
                      value: _inviteRole,
                      items: const [
                        DropdownMenuItem(
                          value: 'MANAGER',
                          child: Text('MANAGER'),
                        ),
                        DropdownMenuItem(
                          value: 'MEMBER',
                          child: Text('MEMBER'),
                        ),
                        DropdownMenuItem(
                          value: 'FINANCE',
                          child: Text('FINANCE'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _inviteRole = v);
                      },
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () async {
                        if (_selectedOrgId == null ||
                            _inviteEmailCtrl.text.trim().isEmpty) {
                          return;
                        }
                        final bps =
                            int.tryParse(_revShareCtrl.text.trim()) ?? 2000;
                        final err = await service.inviteOrganizationMember(
                          orgId: _selectedOrgId!,
                          email: _inviteEmailCtrl.text,
                          role: _inviteRole,
                          revenueShareBps: bps.clamp(0, 10000),
                        );
                        if (context.mounted) {
                          _inviteEmailCtrl.clear();
                          showNorthstarSnack(
                            context,
                            err ?? 'Collaborator invited.',
                          );
                        }
                      },
                      child: const Text('Send Invite'),
                    ),
                  ],
                ),
                if (members.isNotEmpty) ...[
                  const Divider(height: 20),
                  ...members.map((m) {
                    final u = (m['user'] as Map<String, dynamic>?) ?? const {};
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(u['fullName']?.toString() ?? 'Member'),
                      subtitle: Text(
                        '${m['role']} · ${((m['revenueShareBps'] as num?)?.toDouble() ?? 0) / 100}% split',
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class NorthstarInsightsProfilePanel extends ConsumerStatefulWidget {
  const NorthstarInsightsProfilePanel({super.key});

  @override
  ConsumerState<NorthstarInsightsProfilePanel> createState() =>
      _NorthstarInsightsProfilePanelState();
}

class _NorthstarInsightsProfilePanelState
    extends ConsumerState<NorthstarInsightsProfilePanel> {
  final _headlineCtrl = TextEditingController();
  final _rateCtrl = TextEditingController(text: '1200');
  final _skillsCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  bool _hydrated = false;

  @override
  void dispose() {
    _headlineCtrl.dispose();
    _rateCtrl.dispose();
    _skillsCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(freelanceServiceProvider);
    final a = service.analytics;
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final fp = service.freelancerProfile;
    if (!_hydrated && fp != null) {
      _hydrated = true;
      _headlineCtrl.text = (fp['headline'] as String?) ?? '';
      final minor = (fp['hourlyRateMinor'] as num?)?.toInt() ?? 120000;
      _rateCtrl.text = (minor ~/ 100).toString();
      if (fp['skills'] is List) {
        _skillsCtrl.text = (fp['skills'] as List).join(', ');
      }
      _bioCtrl.text = (fp['bio'] as String?) ?? '';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Role Performance Analytics',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: textMain,
                ),
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.2,
                children: [
                  _MetricMini(
                    label: 'Freelancer Win Rate',
                    value:
                        '${a.winRatePct}% (${a.acceptedProposals}/${a.proposalsSent})',
                  ),
                  _MetricMini(
                    label: 'Client Hire Rate',
                    value:
                        '${a.clientConversionPct}% (${a.clientHiredCount}/${a.jobsPosted})',
                  ),
                  _MetricMini(
                    label: 'Verified Earned',
                    value: '₹${a.totalEarnedMinor ~/ 100}',
                  ),
                  _MetricMini(
                    label: 'Tracked Time / Rating',
                    value:
                        '${(a.loggedMinutes / 60).toStringAsFixed(1)}h · ${service.reviewsAverageRating.toStringAsFixed(1)} ★',
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Monthly Cashflow Trend (6 Months)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                ),
              ),
              const SizedBox(height: 8),
              _MonthlyBarChart(series: a.monthlySeries),
              const SizedBox(height: 14),
              _MilestoneBreakdownStrip(
                breakdown: a.freelancerMilestoneBreakdown,
                label: 'Escrow Milestone Status',
              ),
              const SizedBox(height: 12),
              _RateBarRow(
                label: 'Proposal Win Rate',
                pct: a.winRatePct,
                color: const Color(0xFF14A800),
              ),
              const SizedBox(height: 6),
              _RateBarRow(
                label: 'Client Hire Conversion',
                pct: a.clientConversionPct,
                color: const Color(0xFF0F6E00),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Verified Reviews (${service.reviewsReceived.length} received)',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: textMain,
                ),
              ),
              const SizedBox(height: 8),
              if (service.reviewsReceived.isEmpty)
                Text(
                  'Completed milestone contracts earn verified client & specialist ratings here.',
                  style: TextStyle(fontSize: 12, color: textMuted),
                )
              else
                ...service.reviewsReceived.take(4).map((rev) {
                  final author =
                      (rev['author'] as Map<String, dynamic>?)?['fullName'] ??
                      'User';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '$author · ${rev['rating']}/5 ★ — ${rev['comment'] ?? ''}',
                      style: TextStyle(fontSize: 12.5, color: textMain),
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Specialist Public Profile & Rate',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${(service.profileCompleteness?['score'] as num?)?.toInt() ?? 30}% complete · Banner, bio, portfolio & 24+ social links',
                          style: TextStyle(fontSize: 11.5, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF101010),
                      foregroundColor: const Color(0xFFD4FF52),
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const FreelancerProfileEditorScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Open Full Profile Editor'),
                  ),
                  if ((service.profileAccount?['id'] ?? '')
                      .toString()
                      .isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () {
                        final slug =
                            (service.freelancerProfile?['profileSlug'] ??
                                    service.profileAccount?['username'] ??
                                    service.profileAccount?['id'] ??
                                    '')
                                .toString();
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PublicFreelancerProfileScreen(
                              slugOrUserId: slug,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('View Public Portfolio'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _headlineCtrl,
                decoration: const InputDecoration(
                  isDense: true,
                  labelText: 'Headline (e.g. Full-Stack & Flutter Architect)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _rateCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Rate (₹/hr)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _skillsCtrl,
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Skills (comma-separated)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _bioCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  isDense: true,
                  labelText: 'Bio & experience summary',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () async {
                  final skills = _skillsCtrl.text
                      .split(',')
                      .map((e) => e.trim())
                      .where((e) => e.isNotEmpty)
                      .toList();
                  final rate = int.tryParse(_rateCtrl.text.trim()) ?? 1200;
                  final err = await service.upsertFreelancerProfile(
                    headline: _headlineCtrl.text.trim().isEmpty
                        ? 'Full-Stack Specialist'
                        : _headlineCtrl.text.trim(),
                    hourlyRateRupees: rate,
                    skills: skills,
                    bio: _bioCtrl.text,
                  );
                  if (context.mounted) {
                    showNorthstarSnack(
                      context,
                      err ?? 'Specialist profile saved.',
                    );
                  }
                },
                child: const Text('Save Specialist Profile'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricMini extends StatelessWidget {
  const _MetricMini({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.bg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: AppColors.textMuted(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.textMain(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlyBarChart extends StatelessWidget {
  const _MonthlyBarChart({required this.series});
  final List<Map<String, dynamic>> series;

  @override
  Widget build(BuildContext context) {
    final points = series.isNotEmpty
        ? series
        : const [
            {'month': 'M-5', 'earnedMinor': 0, 'spentMinor': 0},
            {'month': 'M-4', 'earnedMinor': 0, 'spentMinor': 0},
            {'month': 'M-3', 'earnedMinor': 0, 'spentMinor': 0},
            {'month': 'M-2', 'earnedMinor': 0, 'spentMinor': 0},
            {'month': 'M-1', 'earnedMinor': 0, 'spentMinor': 0},
            {'month': 'Now', 'earnedMinor': 0, 'spentMinor': 0},
          ];

    return InteractiveSplineChart(
      title: 'Cashflow & Escrow Velocity',
      subtitle: 'Slide or hover across months · Toggle Area / Bars',
      accentColor: const Color(0xFF14A800),
      height: 150,
      points: points.map((p) {
        final earned = ((p['earnedMinor'] as num?)?.toDouble() ?? 0) / 100;
        final spent = ((p['spentMinor'] as num?)?.toDouble() ?? 0) / 100;
        final val = earned >= spent ? earned : spent;
        final monthLabel = (p['month'] ?? '').toString();
        return SplineDataPoint(
          label: monthLabel,
          value: val,
          displayValue: '₹${val.round()}',
          meta: 'Earned ₹${earned.round()} · Spent ₹${spent.round()}',
        );
      }).toList(),
    );
  }
}

class _MilestoneBreakdownStrip extends StatelessWidget {
  const _MilestoneBreakdownStrip({
    required this.breakdown,
    required this.label,
  });
  final Map<String, int> breakdown;
  final String label;

  @override
  Widget build(BuildContext context) {
    final funded = breakdown['funded'] ?? 0;
    final submitted = breakdown['submitted'] ?? 0;
    final settled = breakdown['settled'] ?? 0;
    final pending = breakdown['pending'] ?? 0;
    final total = funded + submitted + settled + pending;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textMain(context),
              ),
            ),
            Text(
              '$total milestones',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMuted(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 8,
            child: total == 0
                ? Container(color: AppColors.cardBorder(context))
                : Row(
                    children: [
                      if (settled > 0)
                        Expanded(
                          flex: settled,
                          child: Container(color: const Color(0xFF14A800)),
                        ),
                      if (funded > 0)
                        Expanded(
                          flex: funded,
                          child: Container(color: const Color(0xFF0EA5E9)),
                        ),
                      if (submitted > 0)
                        Expanded(
                          flex: submitted,
                          child: Container(color: const Color(0xFFF59E0B)),
                        ),
                      if (pending > 0)
                        Expanded(
                          flex: pending,
                          child: Container(color: const Color(0xFFCBD5E1)),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Settled $settled · Funded $funded · Review $submitted · Pending $pending',
          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(context)),
        ),
      ],
    );
  }
}

class _RateBarRow extends StatelessWidget {
  const _RateBarRow({
    required this.label,
    required this.pct,
    required this.color,
  });
  final String label;
  final int pct;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final safePct = pct.clamp(0, 100);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.textMuted(context),
              ),
            ),
            Text(
              '$safePct%',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textMain(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: safePct / 100.0,
            minHeight: 7,
            backgroundColor: AppColors.cardBorder(context),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
