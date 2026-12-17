// ============================================================================
// public_freelancer_profile_screen.dart
// Purpose: Displays a freelancer's public portfolio profile, including hero
// metrics, bio/skills, case-study projects, services, work/education history,
// client reviews, certifications, and social links.
// Role in app: Pushed from freelance talent discovery or profile links; fetches
// public profile data via `freelanceServiceProvider` and links owners to
// `FreelancerProfileEditorScreen`.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/services/freelance_service.dart';
import '../widgets/northstar_modal_sheet.dart';
import 'freelancer_profile_editor_screen.dart';

/// Public read-only view of a freelancer's portfolio, services, and reviews.
class PublicFreelancerProfileScreen extends ConsumerStatefulWidget {
  /// Creates a profile screen resolved by either a custom `slugOrUserId`.
  const PublicFreelancerProfileScreen({super.key, required this.slugOrUserId});

  /// Public URL slug or raw user ID used to fetch the freelancer's portfolio.
  final String slugOrUserId;

  /// Creates the mutable state that loads and renders the public profile.
  @override
  ConsumerState<PublicFreelancerProfileScreen> createState() =>
      _PublicFreelancerProfileScreenState();
}

/// Manages profile loading, active section tab selection, and project modals.
class _PublicFreelancerProfileScreenState
    extends ConsumerState<PublicFreelancerProfileScreen> {
  Map<String, dynamic>? _profile;
  bool _loading = true;
  String? _error;
  int _tabIndex = 0;

  /// Triggers the initial public profile fetch when the screen mounts.
  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Fetches the public portfolio payload and updates loading or error state.
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await ref
        .read(freelanceServiceProvider)
        .fetchPublicPortfolioProfile(widget.slugOrUserId);
    // Guard against calling setState if the user navigated away mid-request.
    if (!mounted) return;
    setState(() {
      _profile = res;
      _loading = false;
      if (res == null) {
        _error =
            'This freelancer profile is private, unpublished, or unavailable.';
      }
    });
  }

  /// Maps a saved banner `preset` key to its fallback gradient color stops.
  List<Color> _presetColors(String? preset) {
    switch (preset) {
      case 'mint-studio':
        return const [Color(0xFF0F6E4A), Color(0xFF0F9D68), Color(0xFF14B8A6)];
      case 'editorial-slate':
        return const [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF334155)];
      case 'indigo-mesh':
        return const [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF4338CA)];
      case 'warm-sand':
        return const [Color(0xFF451A03), Color(0xFF78350F), Color(0xFFB45309)];
      case 'minimal-paper':
        return const [Color(0xFFE2E8F0), Color(0xFFCBD5E1), Color(0xFF94A3B8)];
      case 'obsidian-lime':
      default:
        return const [Color(0xFF101010), Color(0xFF1C2318), Color(0xFF3B4E16)];
    }
  }

  /// Opens a modal dialog showing the full case study for a portfolio `proj`.
  void _openProjectModal(Map<String, dynamic> proj) {
    showDialog<void>(
      context: context,
      builder: (ctx) => NorthstarModalCard(
        title: (proj['title'] ?? 'Project Case Study').toString(),
        subtitle:
            '${proj['category'] ?? 'Portfolio'} · ${proj['projectType'] ?? 'FREELANCE'}',
        icon: Icons.folder_special_rounded,
        maxWidth: 560,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Optional cover image; hidden silently if the URL fails to load.
            if ((proj['coverImageUrl'] ?? '').toString().isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  proj['coverImageUrl'].toString(),
                  height: 170,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if ((proj['role'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Role: ${proj['role']}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted(context),
                  ),
                ),
              ),
            Text(
              (proj['description'] ?? proj['summary'] ?? '').toString(),
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: AppColors.textMain(context),
              ),
            ),
            // Case-study breakdown sections (Problem, Solution, Measured Outcome).
            if ((proj['problem'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              _DetailCallout(
                title: 'Problem',
                body: proj['problem'].toString(),
              ),
            ],
            if ((proj['solution'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              _DetailCallout(
                title: 'Solution',
                body: proj['solution'].toString(),
              ),
            ],
            if ((proj['outcome'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              _DetailCallout(
                title: 'Measured Outcome',
                body: proj['outcome'].toString(),
                highlight: true,
              ),
            ],
            // Validated external links (live demo, GitHub, Figma, video).
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isValidSafeHttpUrl((proj['liveDemoUrl'] ?? '').toString()))
                  FilledButton.icon(
                    onPressed: () => openExternalUrlSafely(
                      context,
                      proj['liveDemoUrl'].toString(),
                      label: 'Live Demo',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF101010),
                      foregroundColor: const Color(0xFFD4FF52),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 15),
                    label: const Text('Live Demo'),
                  ),
                if (isValidSafeHttpUrl((proj['githubUrl'] ?? '').toString()))
                  OutlinedButton.icon(
                    onPressed: () => openExternalUrlSafely(
                      context,
                      proj['githubUrl'].toString(),
                      label: 'GitHub',
                    ),
                    icon: const Icon(Icons.code_rounded, size: 15),
                    label: const Text('GitHub Repo'),
                  ),
                if (isValidSafeHttpUrl((proj['figmaUrl'] ?? '').toString()))
                  OutlinedButton.icon(
                    onPressed: () => openExternalUrlSafely(
                      context,
                      proj['figmaUrl'].toString(),
                      label: 'Figma',
                    ),
                    icon: const Icon(Icons.design_services_outlined, size: 15),
                    label: const Text('Figma'),
                  ),
                if (isValidSafeHttpUrl((proj['videoUrl'] ?? '').toString()))
                  OutlinedButton.icon(
                    onPressed: () => openExternalUrlSafely(
                      context,
                      proj['videoUrl'].toString(),
                      label: 'Video Demo',
                    ),
                    icon: const Icon(
                      Icons.play_circle_outline_rounded,
                      size: 15,
                    ),
                    label: const Text('Video Demo'),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// Builds loading/error fallbacks or the full responsive portfolio layout.
  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authControllerProvider).valueOrNull;
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    // Show a full-screen spinner while fetching the initial profile payload.
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // Show an unavailable/retry state if the profile is private or failed to load.
    if (_error != null || _profile == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Freelancer Portfolio')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.person_off_outlined, size: 44, color: textMuted),
                const SizedBox(height: 12),
                Text(
                  _error ?? 'Portfolio unavailable.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: textMain),
                ),
                const SizedBox(height: 14),
                FilledButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }

    // Unpack nested profile fields, metrics, and typed lists with safe defaults.
    final p = _profile!;
    final userMap = (p['user'] as Map<String, dynamic>?) ?? const {};
    final stats = (p['stats'] as Map<String, dynamic>?) ?? const {};
    final verifiedCreds =
        (p['verifiedCredentials'] as Map<String, dynamic>?) ?? const {};
    final university = userMap['university'] as Map<String, dynamic>?;
    final displayName =
        (p['displayName'] ?? userMap['fullName'] ?? 'Specialist').toString();
    final headline = (p['headline'] ?? 'Northstar Freelancer').toString();
    final avatarUrl = (userMap['avatarUrl'] ?? '').toString();
    final bannerUrl = (p['bannerUrl'] ?? '').toString();
    final isOwner = me?.id != null && me!.id == p['userId']?.toString();
    final rateMinor = (p['hourlyRateMinor'] as num?)?.toInt() ?? 0;
    final currency = (p['currency'] ?? 'INR').toString();
    final rateText =
        '${currency == "USD" ? "\$" : "₹"}${(rateMinor / 100).round()}/hr';
    final slug = (p['profileSlug'] ?? userMap['username'] ?? p['userId'] ?? '')
        .toString();

    final projects = ((p['portfolioProjects'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final services = ((p['services'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final workHistory = ((p['workHistory'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final education = ((p['education'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final certs = ((p['certificationsJson'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final socialLinks = ((p['socialLinksJson'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((l) => isValidSafeHttpUrl((l['url'] ?? '').toString()))
        .toList();
    final reviews = ((userMap['receivedReviews'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final skillsDetail = ((p['skillsDetailJson'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final flatSkills = ((p['skills'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();

    // Tab labels include live item counts so visitors can scan available sections.
    final tabs = [
      'Overview',
      'Portfolio (${projects.length})',
      'Services (${services.length})',
      'Experience',
      'Reviews (${reviews.length + certs.length})',
      'Social Links (${socialLinks.length})',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(displayName, overflow: TextOverflow.ellipsis),
        actions: [
          // Copy the shareable web portfolio link to the device clipboard.
          IconButton(
            tooltip: 'Copy Public Portfolio URL',
            onPressed: () async {
              final url = 'https://workspace-campus.vercel.app/u/$slug';
              await Clipboard.setData(ClipboardData(text: url));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Copied profile link: $url')),
                );
              }
            },
            icon: const Icon(Icons.share_outlined),
          ),
          // Show the Edit button only when the signed-in user owns this profile.
          if (isOwner)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FreelancerProfileEditorScreen(),
                    ),
                  );
                  // Refresh profile data after returning from the editor screen.
                  if (mounted) _load();
                },
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit'),
              ),
            ),
        ],
      ),
      // Constrain width on tablet/desktop viewports while keeping mobile full-width.
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Hero Card with Banner + Avatar + Metrics
              Container(
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Banner image with gradient preset fallback on missing or failed loads.
                    SizedBox(
                      height: 155,
                      width: double.infinity,
                      child: bannerUrl.isNotEmpty
                          ? Image.network(
                              bannerUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: _presetColors(
                                      p['bannerPreset']?.toString(),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: _presetColors(
                                    p['bannerPreset']?.toString(),
                                  ),
                                ),
                              ),
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 32,
                                backgroundColor: const Color(0xFF101010),
                                backgroundImage: avatarUrl.isNotEmpty
                                    ? NetworkImage(avatarUrl)
                                    : null,
                                child: avatarUrl.isEmpty
                                    ? Text(
                                        displayName.trim().isNotEmpty
                                            ? displayName
                                                  .trim()[0]
                                                  .toUpperCase()
                                            : 'U',
                                        style: const TextStyle(
                                          color: Color(0xFFD4FF52),
                                          fontWeight: FontWeight.w800,
                                          fontSize: 22,
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          displayName,
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                            color: textMain,
                                          ),
                                        ),
                                        if (verifiedCreds['universityVerified'] ==
                                                true &&
                                            university != null)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFDCFCEB),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              '✓ ${university['shortCode'] ?? "Campus Verified"}',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF0F6E4A),
                                              ),
                                            ),
                                          ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFD4FF52),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                          child: Text(
                                            (p['availability'] ?? 'AVAILABLE')
                                                .toString()
                                                .replaceAll('_', ' '),
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF101010),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      headline,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: textMain,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      [
                                        rateText,
                                        if ((p['location'] ?? '')
                                            .toString()
                                            .isNotEmpty)
                                          p['location'].toString(),
                                        if ((p['primaryCategory'] ?? '')
                                            .toString()
                                            .isNotEmpty)
                                          p['primaryCategory'].toString(),
                                      ].join(' · '),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if ((p['shortIntro'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              p['shortIntro'].toString(),
                              style: TextStyle(
                                fontSize: 13.5,
                                color: textMain,
                                height: 1.4,
                              ),
                            ),
                          ],
                          // Primary action buttons: bookmark talent, download resume, open web URL.
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (!isOwner)
                                FilledButton.icon(
                                  onPressed: () async {
                                    final err = await ref
                                        .read(freelanceServiceProvider)
                                        .toggleSaveTalent(
                                          p['userId'].toString(),
                                        );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                err ?? 'Updated Saved Talent shortlist.',
                                              ),
                                            ),
                                          );
                                    }
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF101010),
                                    foregroundColor: const Color(0xFFD4FF52),
                                  ),
                                  icon: const Icon(
                                    Icons.bookmark_border_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Save Specialist'),
                                ),
                              if (isValidSafeHttpUrl(
                                (p['resumeUrl'] ?? '').toString(),
                              ))
                                OutlinedButton.icon(
                                  onPressed: () => openExternalUrlSafely(
                                    context,
                                    p['resumeUrl'].toString(),
                                    label: 'Resume PDF',
                                  ),
                                  icon: const Icon(
                                    Icons.download_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Resume'),
                                ),
                              OutlinedButton.icon(
                                onPressed: () => openExternalUrlSafely(
                                  context,
                                  'https://workspace-campus.vercel.app/u/$slug',
                                  label: 'Web Portfolio',
                                ),
                                icon: const Icon(
                                  Icons.open_in_browser_outlined,
                                  size: 16,
                                ),
                                label: const Text('Open Web Profile'),
                              ),
                            ],
                          ),
                          // Key performance and availability metrics strip.
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _StatChip(
                                label: 'Rating',
                                value:
                                    '${((stats['averageRating'] ?? p['averageRating'] ?? 0) as num).toStringAsFixed(1)} ★',
                              ),
                              _StatChip(
                                label: 'Completed',
                                value:
                                    '${stats['totalCompletedWork'] ?? p['completedJobs'] ?? 0}',
                              ),
                              _StatChip(
                                label: 'On-Time',
                                value: '${stats['onTimeDeliveryPct'] ?? 100}%',
                              ),
                              _StatChip(
                                label: 'Portfolio',
                                value: '${projects.length}',
                              ),
                              _StatChip(
                                label: 'Capacity',
                                value: '${p['weeklyHours'] ?? 20} hrs/wk',
                              ),
                            ],
                          ),
                          if (socialLinks.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: socialLinks
                                  .map(
                                    (link) => ActionChip(
                                      avatar: const Icon(
                                        Icons.public_rounded,
                                        size: 15,
                                      ),
                                      label: Text(
                                        (link['label'] ??
                                                link['platform'] ??
                                                'Link')
                                            .toString(),
                                      ),
                                      onPressed: () => openExternalUrlSafely(
                                        context,
                                        link['url'].toString(),
                                        label: (link['label'] ?? 'Social link')
                                            .toString(),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Section Tabs
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(right: 20),
                  itemCount: tabs.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) => ChoiceChip(
                    label: Text(tabs[idx]),
                    selected: _tabIndex == idx,
                    onSelected: (_) => setState(() => _tabIndex = idx),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Tab 0: Overview (bio, differentiators, and skills).
              if (_tabIndex == 0) ...[
                _SectionCard(
                  title: 'About & Approach',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (p['bio'] ?? 'No detailed overview written yet.')
                            .toString(),
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          color: textMain,
                        ),
                      ),
                      if ((p['differentiators'] ?? '')
                          .toString()
                          .isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _DetailCallout(
                          title: 'What Makes Me Different',
                          body: p['differentiators'].toString(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _SectionCard(
                  title: 'Skills & Stack',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children:
                        (skillsDetail.isNotEmpty
                                ? skillsDetail.map(
                                    (s) =>
                                        '${s['name']} · ${s['proficiency'] ?? ''}',
                                  )
                                : flatSkills)
                            .map(
                              (label) => Chip(
                                label: Text(
                                  label,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            )
                            .toList(),
                  ),
                ),
              // Tab 1: Portfolio case studies (tapping a card opens the full modal).
              ] else if (_tabIndex == 1) ...[
                if (projects.isEmpty)
                  const _EmptyBox('No portfolio case studies published yet.')
                else
                  ...projects.map(
                    (proj) => InkWell(
                      onTap: () => _openProjectModal(proj),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: card,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if ((proj['coverImageUrl'] ?? '')
                                .toString()
                                .isNotEmpty) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.network(
                                  proj['coverImageUrl'].toString(),
                                  height: 150,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            Text(
                              (proj['title'] ?? '').toString(),
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              (proj['summary'] ?? proj['description'] ?? '')
                                  .toString(),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: textMuted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tap to inspect full case study & live links →',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F9D68),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              // Tab 2: Packaged freelance services and starting prices.
              ] else if (_tabIndex == 2) ...[
                if (services.isEmpty)
                  const _EmptyBox('No packaged services published yet.')
                else
                  ...services.map(
                    (s) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (s['title'] ?? '').toString(),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: textMain,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${s['category'] ?? ''} · ${s['deliveryDays'] ?? 3}d delivery',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'From ${((s['startingPriceMinor'] as num?) ?? 0) ~/ 100} ${s['currency'] ?? 'INR'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F9D68),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              // Tab 3: Work history and academic/university credentials.
              ] else if (_tabIndex == 3) ...[
                _SectionCard(
                  title: 'Work History',
                  child: workHistory.isEmpty
                      ? Text(
                          'No work history entries added yet.',
                          style: TextStyle(fontSize: 12.5, color: textMuted),
                        )
                      : Column(
                          children: workHistory
                              .map(
                                (w) => ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    '${w['title'] ?? ''} · ${w['company'] ?? ''}',
                                  ),
                                  subtitle: Text(
                                    '${w['employmentType'] ?? ''} · ${w['startDate'] ?? ''} – ${w['current'] == true ? "Present" : (w['endDate'] ?? "")}\n${w['responsibilities'] ?? ""}',
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
                const SizedBox(height: 12),
                _SectionCard(
                  title: 'Education & Academics',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (university != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'Verified Institution: ${university['name']} (${university['shortCode']})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F9D68),
                            ),
                          ),
                        ),
                      if (education.isEmpty)
                        Text(
                          'No extra education rows added.',
                          style: TextStyle(fontSize: 12.5, color: textMuted),
                        )
                      else
                        ...education.map(
                          (ed) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${ed['degree'] ?? ''} — ${ed['institution'] ?? ''}',
                            ),
                            subtitle: Text(
                              '${ed['department'] ?? ''} (${ed['startYear'] ?? ''} - ${ed['graduationYear'] ?? ''})',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              // Tab 4: Verified client reviews and certifications/awards.
              ] else if (_tabIndex == 4) ...[
                _SectionCard(
                  title: 'Verified Client Reviews (${reviews.length})',
                  child: reviews.isEmpty
                      ? Text(
                          'No verified contract reviews yet.',
                          style: TextStyle(fontSize: 12.5, color: textMuted),
                        )
                      : Column(
                          children: reviews
                              .map(
                                (r) => ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    '${((r['author'] as Map?)?['fullName'] ?? 'Client')} · ${r['rating']}/5 ★',
                                  ),
                                  subtitle: Text(
                                    (r['comment'] ?? '').toString(),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
                const SizedBox(height: 12),
                _SectionCard(
                  title: 'Certifications & Awards (${certs.length})',
                  child: certs.isEmpty
                      ? Text(
                          'No certifications added yet.',
                          style: TextStyle(fontSize: 12.5, color: textMuted),
                        )
                      : Column(
                          children: certs
                              .map(
                                (c) => ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text((c['title'] ?? '').toString()),
                                  subtitle: Text(
                                    '${c['issuer'] ?? ''} · ${c['issueDate'] ?? ''}',
                                  ),
                                  trailing:
                                      isValidSafeHttpUrl(
                                        (c['credentialUrl'] ?? '').toString(),
                                      )
                                      ? IconButton(
                                          icon: const Icon(
                                            Icons.open_in_new_rounded,
                                          ),
                                          onPressed: () =>
                                              openExternalUrlSafely(
                                                context,
                                                c['credentialUrl'].toString(),
                                                label: 'Credential',
                                              ),
                                        )
                                      : null,
                                ),
                              )
                              .toList(),
                        ),
                ),
              // Tab 5: Validated external and social profile links.
              ] else ...[
                _SectionCard(
                  title: 'Social & External Links (${socialLinks.length})',
                  child: socialLinks.isEmpty
                      ? Text(
                          'No social or external profile links added yet.',
                          style: TextStyle(fontSize: 12.5, color: textMuted),
                        )
                      : Column(
                          children: socialLinks
                              .map(
                                (l) => ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(
                                    Icons.link_rounded,
                                    color: Color(0xFF0F9D68),
                                  ),
                                  title: Text(
                                    (l['label'] ?? l['platform'] ?? '')
                                        .toString(),
                                  ),
                                  subtitle: Text(
                                    (l['url'] ?? '').toString(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: const Icon(
                                    Icons.open_in_new_rounded,
                                    size: 18,
                                  ),
                                  onTap: () => openExternalUrlSafely(
                                    context,
                                    l['url'].toString(),
                                    label: (l['label'] ?? 'Link').toString(),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact metric pill displaying a single portfolio stat `label` and `value`.
class _StatChip extends StatelessWidget {
  /// Creates a stat chip with a muted `label` and bold `value`.
  const _StatChip({required this.label, required this.value});
  final String label;
  final String value;

  /// Builds the bordered stat chip container.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.bg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: AppColors.textMuted(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textMain(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded card wrapper with a section `title` header and `child` body.
class _SectionCard extends StatelessWidget {
  /// Creates a titled section card.
  const _SectionCard({required this.title, required this.child});
  final String title;
  final Widget child;

  /// Builds the section container and renders `title` above `child`.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textMain(context),
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Highlighted callout box used inside project modals and the overview tab.
class _DetailCallout extends StatelessWidget {
  /// Creates a callout block, optionally accented green when `highlight` is true.
  const _DetailCallout({
    required this.title,
    required this.body,
    this.highlight = false,
  });

  final String title;
  final String body;
  final bool highlight;

  /// Builds the callout container with neutral or highlighted styling.
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFDCFCEB) : AppColors.bg(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: highlight
                  ? const Color(0xFF0F6E4A)
                  : AppColors.textMain(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(
              fontSize: 12.5,
              color: highlight
                  ? const Color(0xFF0F6E4A)
                  : AppColors.textMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// Centered empty-state card displayed when a profile tab has no items.
class _EmptyBox extends StatelessWidget {
  /// Creates an empty-state placeholder displaying `text`.
  const _EmptyBox(this.text);
  final String text;

  /// Builds the bordered card containing centered muted `text`.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Center(
        child: Text(
          text,
          style: TextStyle(color: AppColors.textMuted(context)),
        ),
      ),
    );
  }
}
