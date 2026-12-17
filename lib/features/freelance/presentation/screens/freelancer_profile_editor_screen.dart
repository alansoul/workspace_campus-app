// ============================================================================
// freelancer_profile_editor_screen.dart
// Purpose: Multi-section editor screen where freelancers manage and publish
//          their full Northstar portfolio, skills, experience, rates, and privacy.
// Role in app: Pushed from `PublicFreelancerProfileScreen` (and freelance profile
//              flows), persisting changes through `freelanceServiceProvider` with
//              a responsive sidebar (`width >= 880`) on wide screens or tabs on mobile.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../data/services/freelance_service.dart';
import '../widgets/northstar_modal_sheet.dart';
import 'public_freelancer_profile_screen.dart';

/// Catalog of supported external profile platforms as `(platformKey, displayLabel)` pairs.
const _socialPlatformCatalog = <(String, String)>[
  ('github', 'GitHub'),
  ('gitlab', 'GitLab'),
  ('linkedin', 'LinkedIn'),
  ('website', 'Personal Website'),
  ('behance', 'Behance'),
  ('dribbble', 'Dribbble'),
  ('figma', 'Figma Community'),
  ('codepen', 'CodePen'),
  ('stackoverflow', 'Stack Overflow'),
  ('leetcode', 'LeetCode'),
  ('hackerrank', 'HackerRank'),
  ('codeforces', 'Codeforces'),
  ('kaggle', 'Kaggle'),
  ('huggingface', 'Hugging Face'),
  ('medium', 'Medium'),
  ('devto', 'Dev.to'),
  ('youtube', 'YouTube'),
  ('vimeo', 'Vimeo'),
  ('instagram', 'Instagram'),
  ('x', 'X / Twitter'),
  ('facebook', 'Facebook'),
  ('scholar', 'Google Scholar'),
  ('orcid', 'ORCID'),
  ('discord', 'Discord Community'),
  ('custom', 'Custom Link'),
];

/// Built-in gradient banner presets `(presetId, displayLabel, colors)` used when no custom banner image is set.
const _bannerPresets = <(String, String, List<Color>)>[
  ('obsidian-lime', 'Obsidian Lime', [Color(0xFF101010), Color(0xFF3B4E16)]),
  ('mint-studio', 'Mint Studio', [Color(0xFF0F6E4A), Color(0xFF14B8A6)]),
  ('editorial-slate', 'Slate Grid', [Color(0xFF0F172A), Color(0xFF334155)]),
  ('indigo-mesh', 'Indigo', [Color(0xFF1E1B4B), Color(0xFF4338CA)]),
  ('warm-sand', 'Warm Amber', [Color(0xFF451A03), Color(0xFFB45309)]),
  ('minimal-paper', 'Chalk', [Color(0xFFE2E8F0), Color(0xFFCBD5E1)]),
];

/// Multi-step editor screen for building, previewing, and publishing a freelancer profile.
class FreelancerProfileEditorScreen extends ConsumerStatefulWidget {
  /// Creates a `FreelancerProfileEditorScreen`.
  const FreelancerProfileEditorScreen({super.key});

  /// Creates the mutable state for `FreelancerProfileEditorScreen`.
  @override
  ConsumerState<FreelancerProfileEditorScreen> createState() =>
      _FreelancerProfileEditorScreenState();
}

/// Holds form controllers, uploaded media URLs, nested list items, and save state for the profile editor.
class _FreelancerProfileEditorScreenState
    extends ConsumerState<FreelancerProfileEditorScreen> {
  // Active section index (0..9) corresponding to `_sectionLabels`.
  int _sectionIndex = 0;
  // Prevents duplicate submissions while saving a draft or publishing.
  bool _saving = false;
  // Disables image upload buttons while avatar or banner media is uploading.
  bool _uploading = false;
  // Guards `_hydrateFromService` so user edits are not overwritten on widget rebuilds.
  bool _hydrated = false;

  // Identity (core public header fields, location, languages, and media URLs)
  final _displayNameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  final _headlineCtrl = TextEditingController();
  final _shortIntroCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _countryCtrl = TextEditingController(text: 'India');
  final _timezoneCtrl = TextEditingController(text: 'Asia/Kolkata (IST)');
  final _languagesCtrl = TextEditingController(text: 'English');
  String _avatarUrl = '';
  String _bannerUrl = '';
  String _bannerPreset = 'obsidian-lime';
  String _primaryCategory = 'Software & Web Development';
  String _experienceLevel = 'INTERMEDIATE';

  // Overview (specializations, experience summary, bio, and daily stack)
  final _mainSpecCtrl = TextEditingController();
  final _secSpecCtrl = TextEditingController();
  final _yearsExpCtrl = TextEditingController(text: '1');
  final _bioCtrl = TextEditingController();
  final _toolsCtrl = TextEditingController(text: 'Flutter, TypeScript, Figma');
  final _industriesCtrl = TextEditingController();
  final _diffCtrl = TextEditingController();
  final _servicesCtrl = TextEditingController();

  // Lists (structured array sections edited via modals and list actions)
  List<Map<String, dynamic>> _skills = [];
  List<Map<String, dynamic>> _workHistory = [];
  List<Map<String, dynamic>> _education = [];
  List<Map<String, dynamic>> _certifications = [];
  List<Map<String, dynamic>> _socialLinks = [];

  // Business & Privacy (rates in major currency units, availability, resume, and visibility flags)
  String _currency = 'INR';
  final _rateCtrl = TextEditingController(text: '1200');
  final _minBudgetCtrl = TextEditingController(text: '2500');
  final _weeklyHoursCtrl = TextEditingController(text: '25');
  String _availability = 'AVAILABLE';
  String _workPreference = 'REMOTE';
  String _employmentPref = 'FREELANCE';
  String _resumeUrl = '';
  bool _allowResumeDownload = true;
  String _profileVisibility = 'PUBLIC';
  bool _isPublished = true;
  bool _showLocation = true;
  bool _showSocialLinks = true;
  bool _showAvailabilityBadge = true;
  bool _showUniversityBadge = true;

  /// Ordered navigation entries `(sectionTitle, icon)` for the sidebar and mobile chip strip.
  static const _sectionLabels = [
    ('Identity & Banner', Icons.person_outline_rounded),
    ('About & Story', Icons.auto_awesome_outlined),
    ('Skills Matrix', Icons.layers_outlined),
    ('Portfolio Projects', Icons.folder_special_outlined),
    ('Work Experience', Icons.work_outline_rounded),
    ('Education & Campus', Icons.school_outlined),
    ('Certifications', Icons.verified_outlined),
    ('24+ Social Links', Icons.link_rounded),
    ('Rates & Resume', Icons.payments_outlined),
    ('Visibility & Privacy', Icons.lock_outline_rounded),
  ];

  /// Disposes all `TextEditingController` instances when the editor screen is closed.
  @override
  void dispose() {
    _displayNameCtrl.dispose();
    _slugCtrl.dispose();
    _headlineCtrl.dispose();
    _shortIntroCtrl.dispose();
    _locationCtrl.dispose();
    _countryCtrl.dispose();
    _timezoneCtrl.dispose();
    _languagesCtrl.dispose();
    _mainSpecCtrl.dispose();
    _secSpecCtrl.dispose();
    _yearsExpCtrl.dispose();
    _bioCtrl.dispose();
    _toolsCtrl.dispose();
    _industriesCtrl.dispose();
    _diffCtrl.dispose();
    _servicesCtrl.dispose();
    _rateCtrl.dispose();
    _minBudgetCtrl.dispose();
    _weeklyHoursCtrl.dispose();
    super.dispose();
  }

  /// Populates form controllers and list state once from `service` on initial build.
  void _hydrateFromService(FreelanceService service) {
    if (_hydrated) return;
    _hydrated = true;
    final acc = service.profileAccount ?? const {};
    final fp = service.freelancerProfile ?? const {};

    // Hydrate identity fields, falling back to account-level values when profile fields are blank.
    _avatarUrl = (acc['avatarUrl'] ?? '').toString();
    _displayNameCtrl.text = (fp['displayName'] ?? acc['fullName'] ?? '')
        .toString();
    _slugCtrl.text = (fp['profileSlug'] ?? acc['username'] ?? '').toString();
    _bannerUrl = (fp['bannerUrl'] ?? '').toString();
    _bannerPreset = (fp['bannerPreset'] ?? 'obsidian-lime').toString();
    _primaryCategory = (fp['primaryCategory'] ?? 'Software & Web Development')
        .toString();
    _experienceLevel = (fp['experienceLevel'] ?? 'INTERMEDIATE').toString();
    _headlineCtrl.text = (fp['headline'] ?? '').toString();
    _shortIntroCtrl.text = (fp['shortIntro'] ?? '').toString();
    _locationCtrl.text = (fp['location'] ?? '').toString();
    _countryCtrl.text = (fp['country'] ?? 'India').toString();
    _timezoneCtrl.text = (fp['timezone'] ?? 'Asia/Kolkata (IST)').toString();
    final langs = fp['languages'];
    if (langs is List && langs.isNotEmpty) {
      _languagesCtrl.text = langs.join(', ');
    }

    // Hydrate overview and narrative fields.
    _mainSpecCtrl.text = (fp['mainSpecialization'] ?? '').toString();
    _secSpecCtrl.text = (fp['secondarySpecialization'] ?? '').toString();
    _yearsExpCtrl.text = '${fp['yearsExperience'] ?? 1}';
    _bioCtrl.text = (fp['bio'] ?? acc['bio'] ?? '').toString();
    if (fp['tools'] is List) {
      _toolsCtrl.text = (fp['tools'] as List).join(', ');
    }
    if (fp['preferredIndustries'] is List) {
      _industriesCtrl.text = (fp['preferredIndustries'] as List).join(', ');
    }
    _diffCtrl.text = (fp['differentiators'] ?? '').toString();
    _servicesCtrl.text = (fp['servicesOfferedSummary'] ?? '').toString();

    // Hydrate structured lists; fall back to converting legacy flat skill strings if needed.
    if (fp['skillsDetailJson'] is List) {
      _skills = (fp['skillsDetailJson'] as List)
          .whereType<Map<String, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } else if (fp['skills'] is List) {
      _skills = (fp['skills'] as List)
          .map(
            (s) => {
              'name': s.toString(),
              'category': 'General',
              'proficiency': 'INTERMEDIATE',
              'yearsUsed': 2,
              'featured': true,
            },
          )
          .toList();
    }
    if (fp['workHistory'] is List) {
      _workHistory = (fp['workHistory'] as List)
          .whereType<Map<String, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (fp['education'] is List) {
      _education = (fp['education'] as List)
          .whereType<Map<String, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (fp['certificationsJson'] is List) {
      _certifications = (fp['certificationsJson'] as List)
          .whereType<Map<String, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (fp['socialLinksJson'] is List) {
      _socialLinks = (fp['socialLinksJson'] as List)
          .whereType<Map<String, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    // Convert stored minor currency units (paise/cents) to whole major units for editing.
    _currency = fp['currency']?.toString() == 'USD' ? 'USD' : 'INR';
    _rateCtrl.text =
        '${((fp['hourlyRateMinor'] as num?)?.toInt() ?? 120000) ~/ 100}';
    _minBudgetCtrl.text =
        '${((fp['minBudgetMinor'] as num?)?.toInt() ?? 0) ~/ 100}';
    _weeklyHoursCtrl.text = '${fp['weeklyHours'] ?? 25}';
    _availability = (fp['availability'] ?? 'AVAILABLE').toString();
    _workPreference = (fp['workPreference'] ?? 'REMOTE').toString();
    _employmentPref = (fp['employmentPref'] ?? 'FREELANCE').toString();
    _resumeUrl = (fp['resumeUrl'] ?? '').toString();
    _allowResumeDownload = fp['allowResumeDownload'] != false;
    _profileVisibility = (fp['profileVisibility'] ?? 'PUBLIC').toString();
    _isPublished = fp['isPublished'] != false;
    _showLocation = fp['showLocation'] != false;
    _showSocialLinks = fp['showSocialLinks'] != false;
    _showAvailabilityBadge = fp['showAvailabilityBadge'] != false;
    _showUniversityBadge = fp['showUniversityBadge'] != false;
  }

  /// Opens the device gallery, uploads the chosen image for `mediaRole`, and updates state via `onUrl`.
  Future<void> _pickAndUploadImage(
    String mediaRole,
    ValueChanged<String> onUrl,
  ) async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      final url = await ref
          .read(freelanceServiceProvider)
          .uploadProfileMedia(
            bytes: bytes,
            fileName: picked.name,
            mediaRole: mediaRole,
          );
      if (!mounted) return;
      if (url != null && url.isNotEmpty) {
        setState(() => onUrl(url));
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Uploaded ${picked.name}')));
      } else {
        // Fallback feedback when upload returns null/empty.
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Upload failed. Check connection or image format.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  /// Validates required fields and saves the freelancer profile as a draft or live (`publish: true`).
  Future<void> _save({required bool publish}) async {
    // Require at least 3 characters for the headline and jump back to Identity if invalid.
    if (_headlineCtrl.text.trim().length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a headline (at least 3 characters).'),
        ),
      );
      setState(() => _sectionIndex = 0);
      return;
    }
    setState(() => _saving = true);
    // Helper to split comma-separated text inputs into clean non-empty string lists.
    List<String> csv(String s) =>
        s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

    final err = await ref
        .read(freelanceServiceProvider)
        .upsertFullFreelancerProfile({
          'displayName': _displayNameCtrl.text.trim(),
          if (_slugCtrl.text.trim().isNotEmpty)
            'profileSlug': _slugCtrl.text.trim(),
          'avatarUrl': _avatarUrl.trim(),
          'bannerUrl': _bannerUrl.trim(),
          'bannerPreset': _bannerPreset,
          'primaryCategory': _primaryCategory,
          'experienceLevel': _experienceLevel,
          'headline': _headlineCtrl.text.trim(),
          'shortIntro': _shortIntroCtrl.text.trim(),
          'location': _locationCtrl.text.trim(),
          'country': _countryCtrl.text.trim(),
          'timezone': _timezoneCtrl.text.trim(),
          'languages': csv(_languagesCtrl.text),
          'mainSpecialization': _mainSpecCtrl.text.trim(),
          'secondarySpecialization': _secSpecCtrl.text.trim(),
          'yearsExperience': int.tryParse(_yearsExpCtrl.text.trim()) ?? 1,
          'bio': _bioCtrl.text.trim(),
          'tools': csv(_toolsCtrl.text),
          'preferredIndustries': csv(_industriesCtrl.text),
          'differentiators': _diffCtrl.text.trim(),
          'servicesOfferedSummary': _servicesCtrl.text.trim(),
          'skills': _skills.map((s) => s['name'].toString()).toList(),
          'skillsDetailJson': _skills,
          'workHistory': _workHistory,
          'education': _education,
          'certificationsJson': _certifications,
          'socialLinksJson': _socialLinks,
          'currency': _currency,
          // Store currency amounts in minor units (e.g. paise/cents) expected by the backend.
          'hourlyRateMinor': (int.tryParse(_rateCtrl.text.trim()) ?? 0) * 100,
          'minBudgetMinor':
              (int.tryParse(_minBudgetCtrl.text.trim()) ?? 0) * 100,
          'weeklyHours': int.tryParse(_weeklyHoursCtrl.text.trim()) ?? 20,
          'availability': _availability,
          'workPreference': _workPreference,
          'employmentPref': _employmentPref,
          'resumeUrl': _resumeUrl.trim(),
          'allowResumeDownload': _allowResumeDownload,
          'profileVisibility': _profileVisibility,
          'isPublished': publish,
          'showLocation': _showLocation,
          'showSocialLinks': _showSocialLinks,
          'showAvailabilityBadge': _showAvailabilityBadge,
          'showUniversityBadge': _showUniversityBadge,
        });
    if (!mounted) return;
    // Clear saving spinner and sync `_isPublished` only when the request succeeded (`err == null`).
    setState(() {
      _saving = false;
      if (err == null) _isPublished = publish;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err ??
              (publish
                  ? 'Profile saved & published live!'
                  : 'Profile draft saved.'),
        ),
      ),
    );
  }

  /// Shows a modal dialog to create and append a structured skill entry to `_skills`.
  Future<void> _openAddSkillModal() async {
    final nameCtrl = TextEditingController();
    final yearsCtrl = TextEditingController(text: '2');
    String cat = 'Frontend Development';
    String level = 'INTERMEDIATE';

    // StatefulBuilder lets the dialog dropdowns update independently of the parent screen.
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => NorthstarModalCard(
          title: 'Add Structured Skill',
          icon: Icons.layers_outlined,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Skill name (e.g. Flutter)',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: cat,
                isExpanded: true,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Category',
                ),
                items:
                    const [
                          'Frontend Development',
                          'Backend Development',
                          'Mobile Development',
                          'UI/UX Design',
                          'AI & Machine Learning',
                          'Cloud & DevOps',
                          'Video Editing',
                          'General',
                        ]
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                onChanged: (v) => setDlg(() => cat = v ?? cat),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: level,
                      decoration: northstarFieldDecoration(
                        ctx,
                        labelText: 'Proficiency',
                      ),
                      items:
                          const [
                                'BEGINNER',
                                'INTERMEDIATE',
                                'ADVANCED',
                                'EXPERT',
                              ]
                              .map(
                                (l) =>
                                    DropdownMenuItem(value: l, child: Text(l)),
                              )
                              .toList(),
                      onChanged: (v) => setDlg(() => level = v ?? level),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: yearsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: northstarFieldDecoration(
                        ctx,
                        labelText: 'Years used',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add Skill'),
            ),
          ],
        ),
      ),
    );
    final clean = nameCtrl.text.trim();
    final yrs = int.tryParse(yearsCtrl.text.trim()) ?? 1;
    nameCtrl.dispose();
    yearsCtrl.dispose();
    if (ok == true && clean.isNotEmpty) {
      setState(() {
        // Automatically mark up to the first 6 skills as featured on the profile header.
        _skills.add({
          'name': clean,
          'category': cat,
          'proficiency': level,
          'yearsUsed': yrs,
          'featured': _skills.length < 6,
        });
      });
    }
  }

  /// Opens a modal dialog to create a new portfolio project or edit an `existing` case study.
  Future<void> _openPortfolioModal({Map<String, dynamic>? existing}) async {
    final titleCtrl = TextEditingController(
      text: (existing?['title'] ?? '').toString(),
    );
    final roleCtrl = TextEditingController(
      text: (existing?['role'] ?? '').toString(),
    );
    final descCtrl = TextEditingController(
      text: (existing?['description'] ?? '').toString(),
    );
    final problemCtrl = TextEditingController(
      text: (existing?['problem'] ?? '').toString(),
    );
    final outcomeCtrl = TextEditingController(
      text: (existing?['outcome'] ?? '').toString(),
    );
    final githubCtrl = TextEditingController(
      text: (existing?['githubUrl'] ?? '').toString(),
    );
    final demoCtrl = TextEditingController(
      text: (existing?['liveDemoUrl'] ?? '').toString(),
    );
    final stackCtrl = TextEditingController(
      text: existing?['techStack'] is List
          ? (existing!['techStack'] as List).join(', ')
          : '',
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => NorthstarModalCard(
        title: existing == null
            ? 'New Portfolio Case Study'
            : 'Edit Case Study',
        icon: Icons.folder_special_outlined,
        maxWidth: 540,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Project title *',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: roleCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Your role (e.g. Lead Developer)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              maxLines: 3,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Project description *',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: problemCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Problem solved',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: outcomeCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Measured outcome',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: githubCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'GitHub URL',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: demoCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Live Demo URL',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: stackCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Tech stack (comma-separated)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(existing == null ? 'Publish Project' : 'Update'),
          ),
        ],
      ),
    );
    // Only persist when confirmed and both required fields (title and description) are filled.
    if (ok == true &&
        titleCtrl.text.trim().isNotEmpty &&
        descCtrl.text.trim().isNotEmpty) {
      await ref
          .read(freelanceServiceProvider)
          .savePortfolioProject(
            projectId: existing?['id']?.toString(),
            payload: {
              'title': titleCtrl.text.trim(),
              'role': roleCtrl.text.trim(),
              'description': descCtrl.text.trim(),
              'problem': problemCtrl.text.trim(),
              'outcome': outcomeCtrl.text.trim(),
              'githubUrl': githubCtrl.text.trim(),
              'liveDemoUrl': demoCtrl.text.trim(),
              'techStack': stackCtrl.text
                  .split(',')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList(),
              'isPinned': true,
            },
          );
    }
    titleCtrl.dispose();
    roleCtrl.dispose();
    descCtrl.dispose();
    problemCtrl.dispose();
    outcomeCtrl.dispose();
    githubCtrl.dispose();
    demoCtrl.dispose();
    stackCtrl.dispose();
  }

  /// Opens a modal dialog to add a validated HTTP/HTTPS external or social profile link.
  Future<void> _openSocialLinkModal() async {
    String platform = 'github';
    final labelCtrl = TextEditingController(text: 'GitHub');
    final urlCtrl = TextEditingController();
    final handleCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => NorthstarModalCard(
          title: 'Add Social or External Link',
          subtitle:
              '24+ supported developer, design, portfolio & academic links.',
          icon: Icons.link_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: platform,
                isExpanded: true,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Platform',
                ),
                items: _socialPlatformCatalog
                    .map(
                      (p) => DropdownMenuItem(value: p.$1, child: Text(p.$2)),
                    )
                    .toList(),
                onChanged: (v) {
                  final next = v ?? 'github';
                  final found = _socialPlatformCatalog
                      .where((e) => e.$1 == next)
                      .firstOrNull;
                  setDlg(() {
                    platform = next;
                    if (found != null) labelCtrl.text = found.$2;
                  });
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: labelCtrl,
                decoration: northstarFieldDecoration(ctx, labelText: 'Label'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'URL (https://...) *',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: handleCtrl,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: '@handle (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add Link'),
            ),
          ],
        ),
      ),
    );
    final url = urlCtrl.text.trim();
    final label = labelCtrl.text.trim();
    final handle = handleCtrl.text.trim();
    labelCtrl.dispose();
    urlCtrl.dispose();
    handleCtrl.dispose();
    if (ok == true) {
      // Reject non-HTTP(S) or malformed URLs before adding to `_socialLinks`.
      if (!isValidSafeHttpUrl(url)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Enter a valid https:// or http:// link.'),
            ),
          );
        }
        return;
      }
      setState(() {
        _socialLinks.add({
          'id': 'link-${DateTime.now().millisecondsSinceEpoch}',
          'platform': platform,
          'label': label.isEmpty ? platform : label,
          'url': url,
          if (handle.isNotEmpty) 'handle': handle,
          'visible': true,
          'featured': _socialLinks.length < 4,
          'sortOrder': _socialLinks.length,
        });
      });
    }
  }

  /// Renders the active editor form section based on `_sectionIndex` (`0` through `9`).
  Widget _buildActiveSection(FreelanceService service) {
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    final acc = service.profileAccount ?? const {};
    final uni = acc['university'] as Map<String, dynamic>?;
    final projects = service.portfolioProjects;

    switch (_sectionIndex) {
      // Section 0: Identity, banner/avatar media, preset gradients, and location details.
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banner preview: custom uploaded image or selected gradient preset fallback.
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 130,
                width: double.infinity,
                child: _bannerUrl.isNotEmpty
                    ? Image.network(_bannerUrl, fit: BoxFit.cover)
                    : Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: _bannerPresets
                                .firstWhere(
                                  (b) => b.$1 == _bannerPreset,
                                  orElse: () => _bannerPresets.first,
                                )
                                .$3,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _uploading
                      ? null
                      : () => _pickAndUploadImage(
                          'banner',
                          (u) => _bannerUrl = u,
                        ),
                  icon: const Icon(Icons.panorama_outlined, size: 16),
                  label: Text(_uploading ? 'Uploading...' : 'Upload Banner'),
                ),
                OutlinedButton.icon(
                  onPressed: _uploading
                      ? null
                      : () => _pickAndUploadImage(
                          'avatar',
                          (u) => _avatarUrl = u,
                        ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: const Text('Upload Photo'),
                ),
                if (_bannerUrl.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _bannerUrl = ''),
                    child: const Text('Reset Banner'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _bannerPresets
                  .map(
                    (b) => ChoiceChip(
                      label: Text(b.$2),
                      selected: _bannerPreset == b.$1 && _bannerUrl.isEmpty,
                      onSelected: (_) => setState(() {
                        _bannerPreset = b.$1;
                        _bannerUrl = '';
                      }),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _displayNameCtrl,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'Display name *',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _slugCtrl,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'Public URL handle (/u/slug)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _headlineCtrl,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'Professional headline *',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _shortIntroCtrl,
              maxLines: 2,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'Short intro',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _locationCtrl,
                    decoration: northstarFieldDecoration(
                      context,
                      labelText: 'City / State',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _timezoneCtrl,
                    decoration: northstarFieldDecoration(
                      context,
                      labelText: 'Timezone',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _languagesCtrl,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'Languages (comma-separated)',
              ),
            ),
          ],
        );

      // Section 1: About & Story (specializations, bio, tools, and differentiators).
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _mainSpecCtrl,
                    decoration: northstarFieldDecoration(
                      context,
                      labelText: 'Main specialization',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _secSpecCtrl,
                    decoration: northstarFieldDecoration(
                      context,
                      labelText: 'Secondary specialization',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _yearsExpCtrl,
              keyboardType: TextInputType.number,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'Years of experience',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _bioCtrl,
              maxLines: 5,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'Detailed About Me',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _toolsCtrl,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'Daily tools & stack',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _diffCtrl,
              maxLines: 2,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'What makes you different?',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _servicesCtrl,
              maxLines: 2,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'What clients can hire you for',
              ),
            ),
          ],
        );

      // Section 2: Skills Matrix (add structured skills or delete existing entries).
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton.tonalIcon(
              onPressed: _openAddSkillModal,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Structured Skill'),
            ),
            const SizedBox(height: 12),
            ..._skills.asMap().entries.map(
              (e) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text((e.value['name'] ?? '').toString()),
                  subtitle: Text(
                    '${e.value['category'] ?? ''} · ${e.value['proficiency'] ?? ''} · ${e.value['yearsUsed'] ?? 1}y',
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.redAccent,
                    ),
                    onPressed: () => setState(() => _skills.removeAt(e.key)),
                  ),
                ),
              ),
            ),
          ],
        );

      // Section 3: Portfolio Projects (managed directly via FreelanceService API).
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => _openPortfolioModal(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Portfolio Case Study'),
            ),
            const SizedBox(height: 12),
            ...projects.map(
              (p) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text((p['title'] ?? '').toString()),
                  subtitle: Text(
                    (p['summary'] ?? p['description'] ?? '').toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _openPortfolioModal(existing: p),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.redAccent,
                        ),
                        onPressed: () => ref
                            .read(freelanceServiceProvider)
                            .deletePortfolioProject(p['id'].toString()),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );

      // Section 4: Work Experience (inline modal prepends new entries to `_workHistory`).
      case 4:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton.tonalIcon(
              onPressed: () async {
                final title = TextEditingController();
                final comp = TextEditingController();
                final resp = TextEditingController();
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => NorthstarModalCard(
                    title: 'Add Work Experience',
                    body: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: title,
                          decoration: northstarFieldDecoration(
                            ctx,
                            labelText: 'Role Title',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: comp,
                          decoration: northstarFieldDecoration(
                            ctx,
                            labelText: 'Company',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: resp,
                          maxLines: 2,
                          decoration: northstarFieldDecoration(
                            ctx,
                            labelText: 'Highlights',
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                );
                if (ok == true &&
                    title.text.trim().isNotEmpty &&
                    comp.text.trim().isNotEmpty) {
                  setState(() {
                    _workHistory.insert(0, {
                      'id': 'exp-${DateTime.now().millisecondsSinceEpoch}',
                      'title': title.text.trim(),
                      'company': comp.text.trim(),
                      'employmentType': 'Freelance',
                      'workMode': 'Remote',
                      'responsibilities': resp.text.trim(),
                    });
                  });
                }
                title.dispose();
                comp.dispose();
                resp.dispose();
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Experience'),
            ),
            const SizedBox(height: 10),
            ..._workHistory.asMap().entries.map(
              (e) => ListTile(
                title: Text('${e.value['title']} · ${e.value['company']}'),
                subtitle: Text((e.value['responsibilities'] ?? '').toString()),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                  ),
                  onPressed: () => setState(() => _workHistory.removeAt(e.key)),
                ),
              ),
            ),
          ],
        );

      // Section 5: Education & Campus verification status plus academic history entries.
      case 5:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Campus verification banner (institutional link is read-only from Account Settings).
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCEB),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                uni != null
                    ? 'Verified Northstar Institution: ${uni['name']} (${uni['shortCode']}) — roll numbers & KYC docs remain strictly private.'
                    : 'Link your institutional email in Account Settings to show the Verified Campus badge.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF0F6E4A),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () async {
                final inst = TextEditingController();
                final deg = TextEditingController();
                final dept = TextEditingController();
                final grad = TextEditingController();
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => NorthstarModalCard(
                    title: 'Add Education',
                    body: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: inst,
                          decoration: northstarFieldDecoration(
                            ctx,
                            labelText: 'Institution',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: deg,
                          decoration: northstarFieldDecoration(
                            ctx,
                            labelText: 'Degree',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: dept,
                          decoration: northstarFieldDecoration(
                            ctx,
                            labelText: 'Department',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: grad,
                          decoration: northstarFieldDecoration(
                            ctx,
                            labelText: 'Graduation year',
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                );
                if (ok == true &&
                    inst.text.trim().isNotEmpty &&
                    deg.text.trim().isNotEmpty) {
                  setState(() {
                    _education.insert(0, {
                      'id': 'edu-${DateTime.now().millisecondsSinceEpoch}',
                      'institution': inst.text.trim(),
                      'degree': deg.text.trim(),
                      'department': dept.text.trim(),
                      'graduationYear': grad.text.trim(),
                    });
                  });
                }
                inst.dispose();
                deg.dispose();
                dept.dispose();
                grad.dispose();
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Education'),
            ),
            ..._education.asMap().entries.map(
              (e) => ListTile(
                title: Text('${e.value['degree']} — ${e.value['institution']}'),
                subtitle: Text((e.value['department'] ?? '').toString()),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                  ),
                  onPressed: () => setState(() => _education.removeAt(e.key)),
                ),
              ),
            ),
          ],
        );

      // Section 6: Certifications & Hackathon awards with optional safe credential URL.
      case 6:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton.tonalIcon(
              onPressed: () async {
                final title = TextEditingController();
                final issuer = TextEditingController();
                final url = TextEditingController();
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => NorthstarModalCard(
                    title: 'Add Certification or Award',
                    body: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: title,
                          decoration: northstarFieldDecoration(
                            ctx,
                            labelText: 'Certification / Award Title',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: issuer,
                          decoration: northstarFieldDecoration(
                            ctx,
                            labelText: 'Issuer / Competition',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: url,
                          decoration: northstarFieldDecoration(
                            ctx,
                            labelText: 'Credential URL (optional)',
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                );
                if (ok == true &&
                    title.text.trim().isNotEmpty &&
                    issuer.text.trim().isNotEmpty) {
                  setState(() {
                    _certifications.insert(0, {
                      'id': 'cert-${DateTime.now().millisecondsSinceEpoch}',
                      'title': title.text.trim(),
                      'issuer': issuer.text.trim(),
                      'achievementType': 'CERTIFICATION',
                      if (isValidSafeHttpUrl(url.text.trim()))
                        'credentialUrl': url.text.trim(),
                    });
                  });
                }
                title.dispose();
                issuer.dispose();
                url.dispose();
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Certification / Hackathon'),
            ),
            ..._certifications.asMap().entries.map(
              (e) => ListTile(
                title: Text((e.value['title'] ?? '').toString()),
                subtitle: Text((e.value['issuer'] ?? '').toString()),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                  ),
                  onPressed: () =>
                      setState(() => _certifications.removeAt(e.key)),
                ),
              ),
            ),
          ],
        );

      // Section 7: External & Social Links with live browser-open testing.
      case 7:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton.tonalIcon(
              onPressed: _openSocialLinkModal,
              icon: const Icon(Icons.add_link_rounded),
              label: const Text('Add Social / Web Link'),
            ),
            const SizedBox(height: 10),
            ..._socialLinks.asMap().entries.map(
              (e) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(
                    Icons.public_rounded,
                    color: Color(0xFF0F9D68),
                  ),
                  title: Text(
                    (e.value['label'] ?? e.value['platform'] ?? '').toString(),
                  ),
                  subtitle: Text(
                    (e.value['url'] ?? '').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Test Open in Browser',
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        onPressed: () => openExternalUrlSafely(
                          context,
                          e.value['url'].toString(),
                          label: (e.value['label'] ?? 'Link').toString(),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.redAccent,
                        ),
                        onPressed: () =>
                            setState(() => _socialLinks.removeAt(e.key)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );

      // Section 8: Rates, weekly capacity, availability status, and resume download setting.
      case 8:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _currency,
                    decoration: northstarFieldDecoration(
                      context,
                      labelText: 'Currency',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'INR', child: Text('INR (₹)')),
                      DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                    ],
                    onChanged: (v) => setState(() => _currency = v ?? 'INR'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _rateCtrl,
                    keyboardType: TextInputType.number,
                    decoration: northstarFieldDecoration(
                      context,
                      labelText: 'Hourly rate',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _minBudgetCtrl,
                    keyboardType: TextInputType.number,
                    decoration: northstarFieldDecoration(
                      context,
                      labelText: 'Min budget',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _weeklyHoursCtrl,
                    keyboardType: TextInputType.number,
                    decoration: northstarFieldDecoration(
                      context,
                      labelText: 'Weekly hours',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _availability,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'Availability',
              ),
              items:
                  const ['AVAILABLE', 'FULL_TIME', 'PART_TIME', 'UNAVAILABLE']
                      .map(
                        (a) => DropdownMenuItem(
                          value: a,
                          child: Text(a.replaceAll('_', ' ')),
                        ),
                      )
                      .toList(),
              onChanged: (v) =>
                  setState(() => _availability = v ?? _availability),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Allow resume download',
                style: TextStyle(color: textMain, fontSize: 13.5),
              ),
              subtitle: Text(
                'Only active when you attach a resume link.',
                style: TextStyle(color: textMuted, fontSize: 11.5),
              ),
              value: _allowResumeDownload,
              onChanged: (v) => setState(() => _allowResumeDownload = v),
            ),
          ],
        );

      // Section 9 (default): Visibility scope and public profile badge toggles.
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _profileVisibility,
              decoration: northstarFieldDecoration(
                context,
                labelText: 'Profile visibility',
              ),
              items: const [
                DropdownMenuItem(
                  value: 'PUBLIC',
                  child: Text('Public Marketplace & /u/slug'),
                ),
                DropdownMenuItem(
                  value: 'CAMPUS_ONLY',
                  child: Text('Campus Peers Only'),
                ),
                DropdownMenuItem(
                  value: 'PRIVATE',
                  child: Text('Private (Hidden)'),
                ),
              ],
              onChanged: (v) =>
                  setState(() => _profileVisibility = v ?? 'PUBLIC'),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Publish profile live'),
              subtitle: Text(
                _isPublished
                    ? 'Visible according to your selected scope above.'
                    : 'Saved as draft only — hidden from external viewers.',
                style: TextStyle(color: textMuted, fontSize: 11.5),
              ),
              value: _isPublished,
              onChanged: (v) => setState(() => _isPublished = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show city & timezone publicly'),
              value: _showLocation,
              onChanged: (v) => setState(() => _showLocation = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show social & developer links'),
              value: _showSocialLinks,
              onChanged: (v) => setState(() => _showSocialLinks = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show availability badge'),
              value: _showAvailabilityBadge,
              onChanged: (v) => setState(() => _showAvailabilityBadge = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show verified campus badge'),
              value: _showUniversityBadge,
              onChanged: (v) => setState(() => _showUniversityBadge = v),
            ),
          ],
        );
    }
  }

  /// Builds the responsive editor layout with preview action, section navigation, and sticky save bar.
  @override
  Widget build(BuildContext context) {
    final service = ref.watch(freelanceServiceProvider);
    // Hydrate controllers once when service profile data becomes available.
    _hydrateFromService(service);
    final score =
        (service.profileCompleteness?['score'] as num?)?.toInt() ?? 30;
    final accId = (service.profileAccount?['id'] ?? '').toString();
    final previewSlug = _slugCtrl.text.trim().isNotEmpty
        ? _slugCtrl.text.trim()
        : accId;
    // Responsive breakpoint: switch from horizontal chips to a left sidebar at 880px+.
    final isWide = MediaQuery.sizeOf(context).width >= 880;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Full Freelancer Profile Editor'),
        actions: [
          // Open live public preview when a slug or account ID is available.
          if (previewSlug.isNotEmpty)
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PublicFreelancerProfileScreen(
                      slugOrUserId: previewSlug,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('Preview'),
            ),
        ],
      ),
      // Sticky bottom action bar showing completeness score, Save Draft, and Save & Publish.
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            border: Border(
              top: BorderSide(color: AppColors.cardBorder(context)),
            ),
          ),
          child: Row(
            children: [
              Text(
                '$score% Complete',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              OutlinedButton(
                onPressed: _saving ? null : () => _save(publish: false),
                child: const Text('Save Draft'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF101010),
                  foregroundColor: const Color(0xFFD4FF52),
                ),
                onPressed: _saving ? null : () => _save(publish: true),
                child: Text(_saving ? 'Saving...' : 'Save & Publish'),
              ),
            ],
          ),
        ),
      ),
      body: isWide
          // Wide layout (width >= 880): 240px section sidebar beside the scrollable form card.
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 240,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _sectionLabels.length,
                    itemBuilder: (_, idx) {
                      final active = _sectionIndex == idx;
                      return ListTile(
                        dense: true,
                        selected: active,
                        selectedTileColor: const Color(0xFF101010),
                        selectedColor: const Color(0xFFD4FF52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        leading: Icon(_sectionLabels[idx].$2, size: 18),
                        title: Text(
                          _sectionLabels[idx].$1,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        onTap: () => setState(() => _sectionIndex = idx),
                      );
                    },
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AppColors.cardBorder(context),
                        ),
                      ),
                      child: _buildActiveSection(service),
                    ),
                  ),
                ),
              ],
            )
          // Narrow/mobile layout (width < 880): completeness bar, scrollable chip tabs, and form card.
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: LinearProgressIndicator(
                    value: score / 100.0,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(999),
                    color: const Color(0xFF0F9D68),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _sectionLabels.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) => ChoiceChip(
                      label: Text(_sectionLabels[idx].$1),
                      selected: _sectionIndex == idx,
                      onSelected: (_) => setState(() => _sectionIndex = idx),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppColors.cardBorder(context),
                        ),
                      ),
                      child: _buildActiveSection(service),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
