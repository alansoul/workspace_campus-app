import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/device_file_picker_helper.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../../auth/data/models/user_model.dart';
import '../../data/models/academics_models.dart';
import '../../data/services/academics_service.dart';

/// Complete 10-Section University Student Identity & Portfolio View (Mobile & Desktop)
class StudentProfileFullView extends StatefulWidget {
  const StudentProfileFullView({
    super.key,
    required this.service,
    this.fallbackUser,
    this.onAvatarSynced,
    this.customFilePicker,
  });
  final AcademicsService service;
  final UserModel? fallbackUser;
  final void Function(String? avatarUrl)? onAvatarSynced;
  final Future<PickedDeviceFile?> Function(String kind, bool pdfOnly)?
      customFilePicker;

  @override
  State<StudentProfileFullView> createState() => _StudentProfileFullViewState();
}

class _CampusAuthImage extends StatelessWidget {
  const _CampusAuthImage({
    required this.service,
    required this.rawUrl,
    required this.fallback,
  });

  final AcademicsService service;
  final String rawUrl;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final clean = rawUrl.trim();
    if (clean.isEmpty) return fallback;
    if (clean.startsWith('data:')) {
      final comma = clean.indexOf(',');
      if (comma > 0) {
        try {
          final bytes = base64Decode(clean.substring(comma + 1));
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => fallback,
          );
        } catch (_) {
          return fallback;
        }
      }
      return fallback;
    }

    final lower = clean.toLowerCase();
    final isPublicDirectUrl =
        (lower.startsWith('https://') || lower.startsWith('http://')) &&
            !lower.contains('/api/chat/files/') &&
            !lower.contains('/api/chat/proxy-file') &&
            !lower.contains('/raw/upload/');
    if (isPublicDirectUrl) {
      return Image.network(
        clean,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    return FutureBuilder<String>(
      future: service.buildAuthorizedFileUrl(clean),
      builder: (context, snap) {
        final resolved = snap.data;
        if (resolved == null || resolved.isEmpty) return fallback;
        return Image.network(
          resolved,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => fallback,
        );
      },
    );
  }
}

class _StudentProfileFullViewState extends State<StudentProfileFullView> {
  StudentProfileFullModel? _profile;
  bool _loading = true;
  bool _saving = false;
  String? _uploadingKind;
  bool _submittingId = false;
  String? _lastSubmittedFeedback;
  bool _isEdit = false;
  bool _publicPreview = false;
  int _sectionIdx = 0;

  static const _sections = [
    (label: 'Personal', icon: Icons.person_outline_rounded),
    (label: 'Academics', icon: Icons.school_outlined),
    (label: 'ID Verify', icon: Icons.verified_user_outlined),
    (label: 'Skills', icon: Icons.code_rounded),
    (label: 'Portfolio', icon: Icons.folder_special_outlined),
    (label: 'Experience', icon: Icons.work_outline_rounded),
    (label: 'Awards', icon: Icons.emoji_events_outlined),
    (label: 'Socials', icon: Icons.public_rounded),
    (label: 'Career', icon: Icons.description_outlined),
    (label: 'Privacy', icon: Icons.lock_outline_rounded),
  ];

  // Form Controllers synced cleanly with loaded StudentProfileFullModel
  final _fullNameCtrl = TextEditingController();
  final _headlineCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _personalEmailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _countryCtrl = TextEditingController();
  final _universityCtrl = TextEditingController();
  final _deptCtrl = TextEditingController();
  final _degreeCtrl = TextEditingController();
  final _branchCtrl = TextEditingController();
  final _enrollmentCtrl = TextEditingController();
  final _cgpaCtrl = TextEditingController();
  final _mentorCtrl = TextEditingController();
  final _linkedinCtrl = TextEditingController();
  final _githubCtrl = TextEditingController();
  final _leetcodeCtrl = TextEditingController();
  final _codeforcesCtrl = TextEditingController();
  final _youtubeCtrl = TextEditingController();
  final _instagramCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();

  int _semester = 1;
  String _availability = 'OPEN_TO_OPPORTUNITIES';
  String _profileVisibility = 'CAMPUS_ONLY';
  bool _showContactDetails = false;
  bool _showAddress = false;
  bool _showAcademicDetails = true;
  bool _showCgpa = false;
  bool _allowResumeDownload = true;
  bool _allowPublicPreview = true;
  String? _avatarUrl;
  String? _bannerUrl;
  String? _idFrontUrl;
  String? _idBackUrl;
  String? _resumeUrl;
  String? _resumeFileName;

  List<String> _languages = ['English'];
  List<String> _careerInterests = [];
  Map<String, List<Map<String, dynamic>>> _skills = {
    'programming': [],
    'frameworks': [],
    'tools': [],
    'softSkills': [],
  };
  List<Map<String, dynamic>> _portfolio = [];
  List<Map<String, dynamic>> _experience = [];
  List<Map<String, dynamic>> _achievements = [];

  @override
  void initState() {
    super.initState();
    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    final cached = widget.service.studentProfile;
    final initial = cached ?? _fromFallbackUser(widget.fallbackUser);
    if (initial != null) {
      _hydrateFrom(initial);
      _loading = false;
      if (!isTestBinding) {
        _load(silent: true);
      }
    } else if (!isTestBinding) {
      _load();
    } else {
      _loading = false;
    }
  }

  StudentProfileFullModel? _fromFallbackUser(UserModel? user) {
    if (user == null) return null;
    return StudentProfileFullModel(
      userId: user.id,
      fullName: user.fullName,
      bio: user.bio,
      phone: user.phone,
      universityName: user.universityName,
      branch: user.branch ?? 'CSE',
      semester: user.semester ?? 1,
      section: user.section,
      enrollmentNumber: user.rollNumber,
      cgpa: user.cgpa,
      verificationStatus: 'UNVERIFIED',
      accountEmail: user.email,
      socialLinksJson: {
        if ((user.githubUrl ?? '').isNotEmpty) 'github': user.githubUrl,
        if ((user.linkedinUrl ?? '').isNotEmpty) 'linkedin': user.linkedinUrl,
      },
    );
  }

  @override
  void dispose() {
    for (final c in [
      _fullNameCtrl,
      _headlineCtrl,
      _bioCtrl,
      _phoneCtrl,
      _personalEmailCtrl,
      _addressCtrl,
      _cityCtrl,
      _countryCtrl,
      _universityCtrl,
      _deptCtrl,
      _degreeCtrl,
      _branchCtrl,
      _enrollmentCtrl,
      _cgpaCtrl,
      _mentorCtrl,
      _linkedinCtrl,
      _githubCtrl,
      _leetcodeCtrl,
      _codeforcesCtrl,
      _youtubeCtrl,
      _instagramCtrl,
      _websiteCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _hydrateFrom(StudentProfileFullModel p) {
    _profile = p;
    _fullNameCtrl.text = p.fullName;
    _headlineCtrl.text = p.headline ?? '';
    _bioCtrl.text = p.bio ?? '';
    _phoneCtrl.text = p.phone ?? '';
    _personalEmailCtrl.text = p.personalEmail ?? '';
    _addressCtrl.text = p.address ?? '';
    _cityCtrl.text = p.city ?? '';
    _countryCtrl.text = p.country ?? '';
    _universityCtrl.text = p.universityName ?? '';
    _deptCtrl.text = p.department ?? '';
    _degreeCtrl.text = p.degree ?? '';
    _branchCtrl.text = p.branch;
    _semester = p.semester;
    _enrollmentCtrl.text = p.enrollmentNumber ?? '';
    _cgpaCtrl.text = p.cgpa != null ? p.cgpa!.toStringAsFixed(2) : '';
    _mentorCtrl.text = p.facultyMentor ?? '';
    _linkedinCtrl.text = (p.socialLinksJson['linkedin'] ?? '').toString();
    _githubCtrl.text = (p.socialLinksJson['github'] ?? '').toString();
    _leetcodeCtrl.text = (p.socialLinksJson['leetcode'] ?? '').toString();
    _codeforcesCtrl.text = (p.socialLinksJson['codeforces'] ?? '').toString();
    _youtubeCtrl.text = (p.socialLinksJson['youtube'] ?? '').toString();
    _instagramCtrl.text = (p.socialLinksJson['instagram'] ?? '').toString();
    _websiteCtrl.text = (p.socialLinksJson['website'] ?? '').toString();

    _availability = p.availability;
    _profileVisibility = p.profileVisibility;
    _showContactDetails = p.showContactDetails;
    _showAddress = p.showAddress;
    _showAcademicDetails = p.showAcademicDetails;
    _showCgpa = p.showCgpa;
    _allowResumeDownload = p.allowResumeDownload;
    _allowPublicPreview = p.allowPublicPreview;
    _avatarUrl = (p.avatarUrl?.trim().isNotEmpty == true)
        ? p.avatarUrl
        : widget.fallbackUser?.avatarUrl;
    _bannerUrl = p.coverBannerUrl;
    _idFrontUrl = p.idCardFrontUrl;
    _idBackUrl = p.idCardBackUrl;
    _resumeUrl = p.resumeUrl;
    _resumeFileName = p.resumeFileName;
    _languages = List<String>.from(p.languages);
    _careerInterests = List<String>.from(p.careerInterests);
    _portfolio = List<Map<String, dynamic>>.from(p.portfolioJson);
    _experience = List<Map<String, dynamic>>.from(p.experienceJson);
    _achievements = List<Map<String, dynamic>>.from(p.achievementsJson);

    final nextSkills = <String, List<Map<String, dynamic>>>{
      'programming': [],
      'frameworks': [],
      'tools': [],
      'softSkills': [],
    };
    for (final k in nextSkills.keys) {
      final raw = p.skillsJson[k];
      if (raw is List) {
        nextSkills[k] = raw.whereType<Map<String, dynamic>>().toList();
      }
    }
    _skills = nextSkills;
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final loaded = await widget.service.fetchMyStudentProfile();
    if (!mounted) return;
    if (loaded != null) {
      _hydrateFrom(loaded);
    }
    if (_loading) {
      setState(() => _loading = false);
    } else if (loaded != null) {
      setState(() {});
    }
  }

  String _inferUploadMimeType(String fileName, {bool defaultImageJpeg = true}) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.heic')) return 'image/heic';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    return defaultImageJpeg ? 'image/jpeg' : 'image/png';
  }

  Future<PickedDeviceFile?> _pickAssetFile(String kind, bool pdfOnly) async {
    if (widget.customFilePicker != null) {
      return widget.customFilePicker!(kind, pdfOnly);
    }

    final preferGalleryImage =
        !pdfOnly &&
        (kind == 'student_avatar' ||
            kind == 'student_banner' ||
            kind == 'portfolio_screenshot');

    if (preferGalleryImage) {
      try {
        final xfile = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: kind == 'student_banner' ? 1600 : 800,
          maxHeight: kind == 'student_banner' ? 900 : 800,
          imageQuality: 85,
        );
        if (xfile != null) {
          final bytes = await xfile.readAsBytes();
          if (bytes.isNotEmpty) {
            final resolvedName =
                xfile.name.trim().isNotEmpty ? xfile.name.trim() : '$kind.jpg';
            return PickedDeviceFile(
              name: resolvedName,
              bytes: bytes,
              sizeBytes: bytes.lengthInBytes,
            );
          }
        }
        return null;
      } on MissingPluginException {
        // Fallback to native file dialog on headless/desktop targets without image_picker plugin
      } on UnimplementedError {
        // Fallback cleanly to pickDeviceFile
      } catch (_) {
        // Retry via native document picker if gallery picker rejects on a specific OEM Android build
      }
    }

    return pickDeviceFile(
      dialogTitle: 'Select file',
      extensions:
          pdfOnly ? const ['pdf'] : const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
    );
  }

  Future<void> _uploadAsset(String kind, {bool pdfOnly = false}) async {
    if (_uploadingKind != null) return;
    setState(() => _uploadingKind = kind);
    try {
      final picked = await _pickAssetFile(kind, pdfOnly);
      if (picked == null) return;
      if (picked.sizeBytes == 0) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selected file is empty.')),
        );
        return;
      }
      if (picked.sizeBytes > 10 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File exceeds 10MB limit.')),
        );
        return;
      }

      final mimeType = _inferUploadMimeType(
        picked.name,
        defaultImageJpeg: !pdfOnly,
      );
      final normalizedName = picked.name.contains('.')
          ? picked.name
          : '$kind.${mimeType == 'application/pdf' ? 'pdf' : 'jpg'}';

      final res = await widget.service.uploadUniversityAsset(
        kind: kind,
        fileName: normalizedName,
        mimeType: mimeType,
        base64Data: base64Encode(picked.bytes),
      );
      if (!mounted) return;
      if (res == null || res['fileUrl'] == null) {
        final msg =
            widget.service.lastUploadError ?? 'Failed to upload asset.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
        return;
      }
      final url = res['fileUrl'].toString();
      setState(() {
        if (kind == 'student_avatar') _avatarUrl = url;
        if (kind == 'student_banner') _bannerUrl = url;
        if (kind == 'student_id_front') _idFrontUrl = url;
        if (kind == 'student_id_back') _idBackUrl = url;
        if (kind == 'student_resume') {
          _resumeUrl = url;
          _resumeFileName = res['fileName']?.toString() ?? picked.name;
        }
      });

      String? saveErr;
      if (kind == 'student_avatar') {
        saveErr = await widget.service.updateMyStudentProfile({'avatarUrl': url});
        if (saveErr == null) {
          widget.onAvatarSynced?.call(url);
        }
      } else if (kind == 'student_banner') {
        saveErr =
            await widget.service.updateMyStudentProfile({'coverBannerUrl': url});
      }
      if (!mounted) return;
      if (saveErr != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(saveErr)),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            kind == 'student_avatar'
                ? 'Display picture updated.'
                : kind == 'student_banner'
                    ? 'Profile banner updated.'
                    : 'Uploaded ${picked.name}',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _uploadingKind = null);
      }
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final parsedCgpa = double.tryParse(_cgpaCtrl.text.trim());
    final err = await widget.service.updateMyStudentProfile({
      'fullName': _fullNameCtrl.text.trim(),
      'avatarUrl': _avatarUrl ?? '',
      'coverBannerUrl': _bannerUrl ?? '',
      'headline': _headlineCtrl.text.trim(),
      'bio': _bioCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'personalEmail': _personalEmailCtrl.text.trim(),
      'address': _addressCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'country': _countryCtrl.text.trim(),
      'languages': _languages,
      'universityName': _universityCtrl.text.trim(),
      'department': _deptCtrl.text.trim(),
      'degree': _degreeCtrl.text.trim(),
      'branch': _branchCtrl.text.trim().isEmpty ? 'CSE' : _branchCtrl.text.trim(),
      'semester': _semester,
      'enrollmentNumber': _enrollmentCtrl.text.trim(),
      if (parsedCgpa != null && parsedCgpa >= 0 && parsedCgpa <= 10)
        'cgpa': parsedCgpa,
      'facultyMentor': _mentorCtrl.text.trim(),
      'idCardFrontUrl': _idFrontUrl ?? '',
      'idCardBackUrl': _idBackUrl ?? '',
      'skillsJson': _skills,
      'portfolioJson': _portfolio,
      'experienceJson': _experience,
      'achievementsJson': _achievements,
      'socialLinksJson': {
        'linkedin': _linkedinCtrl.text.trim(),
        'github': _githubCtrl.text.trim(),
        'leetcode': _leetcodeCtrl.text.trim(),
        'codeforces': _codeforcesCtrl.text.trim(),
        'youtube': _youtubeCtrl.text.trim(),
        'instagram': _instagramCtrl.text.trim(),
        'website': _websiteCtrl.text.trim(),
      },
      'resumeUrl': _resumeUrl ?? '',
      'resumeFileName': _resumeFileName ?? '',
      'careerInterests': _careerInterests,
      'availability': _availability,
      'profileVisibility': _profileVisibility,
      'showContactDetails': _showContactDetails,
      'showAddress': _showAddress,
      'showAcademicDetails': _showAcademicDetails,
      'showCgpa': _showCgpa,
      'allowResumeDownload': _allowResumeDownload,
      'allowPublicPreview': _allowPublicPreview,
    });
    if (!mounted) return;
    if (widget.service.studentProfile != null) {
      _hydrateFrom(widget.service.studentProfile!);
      widget.onAvatarSynced?.call(widget.service.studentProfile!.avatarUrl);
    } else {
      widget.onAvatarSynced?.call(_avatarUrl);
    }
    setState(() {
      _saving = false;
      if (err == null) _isEdit = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'Student Identity & Portfolio saved.')),
    );
  }

  Future<void> _submitIdVerification() async {
    if ((_idFrontUrl ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(16, 0, 16, 92),
          content: Text('Upload Front ID card first.'),
        ),
      );
      return;
    }
    setState(() => _submittingId = true);
    String? err;
    try {
      err = await widget.service.submitStudentVerification(
        idCardFrontUrl: _idFrontUrl,
        idCardBackUrl: _idBackUrl,
        enrollmentNumber: _enrollmentCtrl.text.trim(),
        fullName: _fullNameCtrl.text.trim(),
      );
    } catch (e) {
      err = e.toString();
    } finally {
      if (mounted) {
        if (widget.service.studentProfile != null) {
          _hydrateFrom(widget.service.studentProfile!);
          widget.onAvatarSynced?.call(widget.service.studentProfile!.avatarUrl);
        } else {
          widget.onAvatarSynced?.call(_avatarUrl);
        }
        setState(() {
          _submittingId = false;
          if (err == null) {
            _lastSubmittedFeedback =
                'Submitted cleanly! Waiting for Campus Admin approval in Admin Shield → People & Orgs → ID Verify (or Web /admin).';
          }
        });
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
        backgroundColor: err == null ? const Color(0xFF047857) : null,
        content: Text(err ??
            'ID card submitted ✓ Queued for Campus Admin review.'),
      ),
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label, {
    int maxLines = 1,
    String? hint,
  }) {
    final enabled = !_publicPreview && _isEdit;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: ctrl,
        enabled: enabled,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(28),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    final status = _profile?.verificationStatus ?? 'UNVERIFIED';
    final completeness = (_profile?.completenessScore ?? 20).clamp(0, 100);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Action Bar
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text('Student Identity & Portfolio',
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800, color: textMain)),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: Text(_publicPreview ? 'Exit Public View' : 'Public Preview'),
                  selected: _publicPreview,
                  onSelected: (v) => setState(() {
                    _publicPreview = v;
                    if (v) _isEdit = false;
                  }),
                ),
                if (!_publicPreview) ...[
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _isEdit = !_isEdit),
                    icon: Icon(_isEdit ? Icons.visibility_outlined : Icons.edit_outlined, size: 16),
                    label: Text(_isEdit ? 'View' : 'Edit Info'),
                  ),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_outlined, size: 16),
                    label: Text(_saving ? 'Saving...' : 'Save'),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Hero Banner & Completeness Meter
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
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF0F766E), Color(0xFF065F46), Color(0xFF0E7490)],
                  ),
                ),
                child: Stack(
                  children: [
                    if ((_bannerUrl ?? '').isNotEmpty)
                      Positioned.fill(
                        child: Opacity(
                          opacity: 0.55,
                          child: _CampusAuthImage(
                            service: widget.service,
                            rawUrl: _bannerUrl!,
                            fallback: const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: status == 'APPROVED'
                                  ? const Color(0xFF10B981)
                                  : status == 'PENDING'
                                      ? const Color(0xFFF59E0B)
                                      : Colors.white24,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              status == 'APPROVED'
                                  ? '✓ Verified University Student'
                                  : 'Verification: $status',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (!_publicPreview)
                            Wrap(
                              spacing: 6,
                              children: [
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: Colors.black26,
                                  ),
                                  onPressed: _uploadingKind != null
                                      ? null
                                      : () => _uploadAsset('student_avatar'),
                                  icon: _uploadingKind == 'student_avatar'
                                      ? const SizedBox(
                                          width: 13,
                                          height: 13,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.face_retouching_natural,
                                          size: 15),
                                  label: Text(
                                    _uploadingKind == 'student_avatar'
                                        ? 'Uploading...'
                                        : 'Change DP',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: Colors.black26,
                                  ),
                                  onPressed: _uploadingKind != null
                                      ? null
                                      : () => _uploadAsset('student_banner'),
                                  icon: _uploadingKind == 'student_banner'
                                      ? const SizedBox(
                                          width: 13,
                                          height: 13,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.camera_alt_outlined,
                                          size: 15),
                                  label: Text(
                                    _uploadingKind == 'student_banner'
                                        ? 'Uploading...'
                                        : 'Banner',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        InkWell(
                          onTap: (_publicPreview || _uploadingKind != null)
                              ? null
                              : () => _uploadAsset('student_avatar'),
                          borderRadius: BorderRadius.circular(32),
                          child: Stack(
                            children: [
                              Container(
                                width: 58,
                                height: 58,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white24,
                                  border: Border.all(color: Colors.white54, width: 2),
                                ),
                                child: (_avatarUrl ?? '').isNotEmpty
                                    ? _CampusAuthImage(
                                        service: widget.service,
                                        rawUrl: _avatarUrl!,
                                        fallback: Center(
                                          child: Text(
                                            (_fullNameCtrl.text.isNotEmpty
                                                    ? _fullNameCtrl.text[0]
                                                    : 'N')
                                                .toUpperCase(),
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 20,
                                                fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          (_fullNameCtrl.text.isNotEmpty
                                                  ? _fullNameCtrl.text[0]
                                                  : 'N')
                                              .toUpperCase(),
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w800),
                                        ),
                                      ),
                              ),
                              if (!_publicPreview)
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF14B8A6),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt,
                                      size: 11,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _fullNameCtrl.text.isNotEmpty
                                    ? _fullNameCtrl.text
                                    : 'Student Name',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800),
                              ),
                              Text(
                                _headlineCtrl.text.isNotEmpty
                                    ? _headlineCtrl.text
                                    : '${_branchCtrl.text} · Sem $_semester',
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                              if (!_publicPreview &&
                                  (_enrollmentCtrl.text.isNotEmpty ||
                                      _cgpaCtrl.text.isNotEmpty)) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    if (_enrollmentCtrl.text.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.white24,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          _enrollmentCtrl.text,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    if (_cgpaCtrl.text.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.white24,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          '${double.tryParse(_cgpaCtrl.text)?.toStringAsFixed(1) ?? _cgpaCtrl.text} / 10.0',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Profile Strength',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: textMain)),
                        Text('$completeness%',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0D9488))),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: completeness / 100.0,
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(999),
                      color: const Color(0xFF0D9488),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 10 Section Navigation Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(_sections.length, (idx) {
              if (_publicPreview && idx == 9) return const SizedBox.shrink();
              final s = _sections[idx];
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  avatar: Icon(s.icon, size: 15),
                  label: Text(s.label, style: const TextStyle(fontSize: 11.5)),
                  selected: _sectionIdx == idx,
                  onSelected: (_) => setState(() => _sectionIdx = idx),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 12),

        // Active Section Panel
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: _buildSectionBody(context, status, textMain, textMuted),
        ),
      ],
    );
  }

  Widget _buildSectionBody(
    BuildContext context,
    String status,
    Color textMain,
    Color textMuted,
  ) {
    switch (_sectionIdx) {
      case 0: // 1. Personal
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field(_fullNameCtrl, 'Full Name'),
            _field(_headlineCtrl, 'Headline'),
            _field(_bioCtrl, 'Bio', maxLines: 3),
            if (!_publicPreview || _showContactDetails) ...[
              _field(_phoneCtrl, 'Phone'),
              _field(_personalEmailCtrl, 'Personal Email'),
            ],
            if (!_publicPreview || _showAddress) ...[
              _field(_addressCtrl, 'Address / Hostel'),
              _field(_cityCtrl, 'City'),
              _field(_countryCtrl, 'Country'),
            ],
            Text('Languages: ${_languages.join(', ')}',
                style: TextStyle(fontSize: 12, color: textMuted)),
          ],
        );

      case 1: // 2. Academic Details
        if (_publicPreview && !_showAcademicDetails) {
          return Text('Hidden by student privacy settings.',
              style: TextStyle(color: textMuted));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field(_universityCtrl, 'University'),
            _field(_deptCtrl, 'Department'),
            _field(_degreeCtrl, 'Degree'),
            _field(_branchCtrl, 'Branch'),
            if (!_publicPreview) _field(_enrollmentCtrl, 'Enrollment No (Always Private)'),
            if (!_publicPreview || _showCgpa) _field(_cgpaCtrl, 'CGPA'),
            _field(_mentorCtrl, 'Faculty Mentor'),
          ],
        );

      case 2: // 3. Student ID Card Verification
        if (_publicPreview) {
          return Text(
            'University ID documents, OCR records, and enrollment numbers are strictly private and never exposed publicly.',
            style: TextStyle(color: textMuted, fontSize: 12.5),
          );
        }
        final ocrJson = _profile?.ocrExtractedJson;
        final ocrName = (ocrJson?['fullName'] ?? '').toString().trim();
        final currentName = _fullNameCtrl.text.trim();
        final hasNameMismatch =
            ocrName.isNotEmpty &&
            currentName.isNotEmpty &&
            ocrName.toLowerCase() != currentName.toLowerCase();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Verification Status: $status',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: status == 'APPROVED'
                    ? const Color(0xFF10B981)
                    : (status == 'PENDING' ? const Color(0xFFF59E0B) : textMain),
              ),
            ),
            if (status == 'PENDING') ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  'Why is status PENDING? Your ID card is uploaded and waiting for Campus Admin approval (Admin Console → Student ID Verifications). You do not need to submit repeatedly.',
                  style: TextStyle(fontSize: 11.5, color: textMain),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _uploadAsset('student_id_front'),
                  icon: const Icon(Icons.badge_outlined, size: 17),
                  label: Text(
                    (_idFrontUrl ?? '').isNotEmpty
                        ? 'Replace Front ID ✓'
                        : 'Upload Front ID *',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _uploadAsset('student_id_back'),
                  icon: const Icon(Icons.credit_card_outlined, size: 17),
                  label: Text(
                    (_idBackUrl ?? '').isNotEmpty
                        ? 'Replace Back ID ✓'
                        : 'Upload Back ID',
                  ),
                ),
              ],
            ),
            if (ocrJson != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OCR Detected Name: ${ocrName.isNotEmpty ? ocrName : "Not clearly read (Admin will inspect)"} · Roll: ${ocrJson['enrollmentNumber'] ?? '—'}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textMain,
                      ),
                    ),
                    if ((ocrJson['universityName'] ?? '').toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          'University: ${ocrJson['universityName']}',
                          style: TextStyle(fontSize: 11.5, color: textMuted),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (hasNameMismatch) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ID Card Name Differs From Account',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Card says "$ocrName", while your account profile is "$currentName". An admin can verify manually, or tap below to sync your profile name:',
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonal(
                      onPressed: _saving
                          ? null
                          : () {
                              setState(() {
                                _fullNameCtrl.text = ocrName;
                              });
                              unawaited(_save());
                            },
                      child: Text('Use "$ocrName" on Profile'),
                    ),
                  ],
                ),
              ),
            ],
            if ((_profile?.verificationNotes ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Review Notes: ${_profile!.verificationNotes}',
                style: TextStyle(fontSize: 11.5, color: textMuted),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _submittingId ? null : _submitIdVerification,
              icon: _submittingId
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.verified_user_rounded, size: 17),
              label: Text(
                _submittingId
                    ? 'Running OCR & Submitting...'
                    : 'Submit ID for Admin Approval',
              ),
            ),
            if (_lastSubmittedFeedback != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  _lastSubmittedFeedback!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: textMain,
                  ),
                ),
              ),
            ],
          ],
        );

      case 3: // 4. Skills
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isEdit && !_publicPreview)
              OutlinedButton.icon(
                onPressed: () async {
                  final ctrl = TextEditingController();
                  String selectedCategory = 'programming';
                  String selectedProficiency = 'Intermediate';
                  await showDialog<void>(
                    context: context,
                    builder: (ctx) => StatefulBuilder(
                      builder: (ctx, setModalState) => AlertDialog(
                        title: const Text('Add Technical / Soft Skill'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DropdownButtonFormField<String>(
                              initialValue: selectedCategory,
                              decoration: const InputDecoration(labelText: 'Category'),
                              items: const [
                                DropdownMenuItem(value: 'programming', child: Text('Programming')),
                                DropdownMenuItem(value: 'frameworks', child: Text('Frameworks & Libraries')),
                                DropdownMenuItem(value: 'tools', child: Text('Tools & Platforms')),
                                DropdownMenuItem(value: 'softSkills', child: Text('Soft Skills')),
                              ],
                              onChanged: (v) {
                                if (v != null) setModalState(() => selectedCategory = v);
                              },
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: ctrl,
                              decoration: const InputDecoration(
                                labelText: 'Skill Name',
                                hintText: 'e.g. Dart, Flutter, PostgreSQL',
                              ),
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              initialValue: selectedProficiency,
                              decoration: const InputDecoration(labelText: 'Proficiency'),
                              items: const [
                                DropdownMenuItem(value: 'Beginner', child: Text('Beginner')),
                                DropdownMenuItem(value: 'Intermediate', child: Text('Intermediate')),
                                DropdownMenuItem(value: 'Advanced', child: Text('Advanced')),
                              ],
                              onChanged: (v) {
                                if (v != null) setModalState(() => selectedProficiency = v);
                              },
                            ),
                          ],
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                          FilledButton(
                            onPressed: () {
                              if (ctrl.text.trim().isNotEmpty) {
                                setState(() {
                                  _skills[selectedCategory] = [
                                    ...?_skills[selectedCategory],
                                    {
                                      'name': ctrl.text.trim(),
                                      'proficiency': selectedProficiency,
                                    },
                                  ];
                                });
                              }
                              Navigator.pop(ctx);
                            },
                            child: const Text('Add'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add Skill'),
              ),
            const SizedBox(height: 8),
            for (final entry in _skills.entries) ...[
              Text(entry.key.toUpperCase(),
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: textMuted)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: entry.value.isEmpty
                    ? [Text('None yet', style: TextStyle(fontSize: 12, color: textMuted))]
                    : entry.value.asMap().entries.map((itemEntry) {
                        final idx = itemEntry.key;
                        final sk = itemEntry.value;
                        return InputChip(
                          label: Text('${sk['name']} · ${sk['proficiency']}',
                              style: const TextStyle(fontSize: 11.5)),
                          onDeleted: (_isEdit && !_publicPreview)
                              ? () {
                                  setState(() {
                                    final next = [...?_skills[entry.key]];
                                    next.removeAt(idx);
                                    _skills[entry.key] = next;
                                  });
                                }
                              : null,
                        );
                      }).toList(),
              ),
              const SizedBox(height: 8),
            ],
          ],
        );

      case 4: // 5. Portfolio
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isEdit && !_publicPreview)
              OutlinedButton.icon(
                onPressed: () async {
                  final t = TextEditingController();
                  final role = TextEditingController();
                  final desc = TextEditingController();
                  final tech = TextEditingController();
                  final live = TextEditingController();
                  final g = TextEditingController();
                  await showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Add Portfolio Project'),
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(controller: t, decoration: const InputDecoration(labelText: 'Project Title *')),
                            TextField(controller: role, decoration: const InputDecoration(labelText: 'Your Role (e.g. Lead Developer)')),
                            TextField(controller: desc, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
                            TextField(controller: tech, decoration: const InputDecoration(labelText: 'Tech Stack (comma separated)')),
                            TextField(controller: live, decoration: const InputDecoration(labelText: 'Live URL (optional)')),
                            TextField(controller: g, decoration: const InputDecoration(labelText: 'GitHub URL (optional)')),
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                        FilledButton(
                          onPressed: () {
                            if (t.text.trim().isNotEmpty) {
                              setState(() {
                                _portfolio.add({
                                  'id': 'p-${DateTime.now().millisecondsSinceEpoch}',
                                  'title': t.text.trim(),
                                  'role': role.text.trim(),
                                  'description': desc.text.trim(),
                                  'technologies': tech.text
                                      .split(',')
                                      .map((e) => e.trim())
                                      .where((e) => e.isNotEmpty)
                                      .toList(),
                                  'liveUrl': live.text.trim(),
                                  'githubUrl': g.text.trim(),
                                });
                              });
                            }
                            Navigator.pop(ctx);
                          },
                          child: const Text('Add'),
                        ),
                      ],
                    ),
                  );
                },
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add Project'),
              ),
            if (_portfolio.isEmpty)
              Text('No portfolio projects yet.', style: TextStyle(color: textMuted))
            else
              ..._portfolio.asMap().entries.map((entry) {
                final idx = entry.key;
                final p = entry.value;
                final link = (p['liveUrl'] ?? p['githubUrl'] ?? '').toString();
                final desc = (p['description'] ?? '').toString();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text((p['title'] ?? 'Project').toString(),
                      style: TextStyle(fontWeight: FontWeight.w700, color: textMain)),
                  subtitle: Text(
                    [
                      if ((p['role'] ?? '').toString().isNotEmpty) p['role'].toString(),
                      if (desc.isNotEmpty) desc,
                      if (link.isNotEmpty) link,
                    ].join(' · '),
                    style: TextStyle(fontSize: 11.5, color: textMuted),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (link.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          onPressed: () => openExternalUrlSafely(context, link),
                        ),
                      if (_isEdit && !_publicPreview)
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                          onPressed: () => setState(() => _portfolio.removeAt(idx)),
                        ),
                    ],
                  ),
                );
              }),
          ],
        );

      case 5: // 6. Experience
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isEdit && !_publicPreview)
              OutlinedButton.icon(
                onPressed: () async {
                  final role = TextEditingController();
                  final org = TextEditingController();
                  final start = TextEditingController();
                  final end = TextEditingController(text: 'Present');
                  final desc = TextEditingController();
                  String type = 'Internship';
                  await showDialog<void>(
                    context: context,
                    builder: (ctx) => StatefulBuilder(
                      builder: (ctx, setModalState) => AlertDialog(
                        title: const Text('Add Experience'),
                        content: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DropdownButtonFormField<String>(
                                initialValue: type,
                                decoration: const InputDecoration(labelText: 'Type'),
                                items: const [
                                  DropdownMenuItem(value: 'Internship', child: Text('Internship')),
                                  DropdownMenuItem(value: 'Research', child: Text('Research')),
                                  DropdownMenuItem(value: 'Club Lead', child: Text('Club / Society Lead')),
                                  DropdownMenuItem(value: 'Freelance', child: Text('Freelance')),
                                ],
                                onChanged: (v) {
                                  if (v != null) setModalState(() => type = v);
                                },
                              ),
                              TextField(controller: role, decoration: const InputDecoration(labelText: 'Role / Title *')),
                              TextField(controller: org, decoration: const InputDecoration(labelText: 'Company / Organization *')),
                              TextField(controller: start, decoration: const InputDecoration(labelText: 'Start Date (e.g. May 2026)')),
                              TextField(controller: end, decoration: const InputDecoration(labelText: 'End Date (e.g. Present)')),
                              TextField(controller: desc, maxLines: 2, decoration: const InputDecoration(labelText: 'Summary')),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                          FilledButton(
                            onPressed: () {
                              if (role.text.trim().isNotEmpty && org.text.trim().isNotEmpty) {
                                setState(() {
                                  _experience.add({
                                    'id': 'exp-${DateTime.now().millisecondsSinceEpoch}',
                                    'type': type,
                                    'role': role.text.trim(),
                                    'organization': org.text.trim(),
                                    'startDate': start.text.trim(),
                                    'endDate': end.text.trim(),
                                    'description': desc.text.trim(),
                                  });
                                });
                              }
                              Navigator.pop(ctx);
                            },
                            child: const Text('Add'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add Experience'),
              ),
            if (_experience.isEmpty)
              Text('No experience entries yet.', style: TextStyle(color: textMuted))
            else
              ..._experience.asMap().entries.map((entry) {
                final idx = entry.key;
                final e = entry.value;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${e['role'] ?? ''} · ${e['organization'] ?? ''}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: textMain)),
                  subtitle: Text('${e['type'] ?? ''} · ${e['startDate'] ?? ''} - ${e['endDate'] ?? ''}'),
                  trailing: (_isEdit && !_publicPreview)
                      ? IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                          onPressed: () => setState(() => _experience.removeAt(idx)),
                        )
                      : null,
                );
              }),
          ],
        );

      case 6: // 7. Achievements
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isEdit && !_publicPreview)
              OutlinedButton.icon(
                onPressed: () async {
                  final title = TextEditingController();
                  final issuer = TextEditingController();
                  final date = TextEditingController();
                  String category = 'Hackathon';
                  await showDialog<void>(
                    context: context,
                    builder: (ctx) => StatefulBuilder(
                      builder: (ctx, setModalState) => AlertDialog(
                        title: const Text('Add Achievement / Certification'),
                        content: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DropdownButtonFormField<String>(
                                initialValue: category,
                                decoration: const InputDecoration(labelText: 'Category'),
                                items: const [
                                  DropdownMenuItem(value: 'Hackathon', child: Text('Hackathon')),
                                  DropdownMenuItem(value: 'Scholarship', child: Text('Scholarship')),
                                  DropdownMenuItem(value: 'Certification', child: Text('Certification')),
                                  DropdownMenuItem(value: 'Competition', child: Text('Competition')),
                                ],
                                onChanged: (v) {
                                  if (v != null) setModalState(() => category = v);
                                },
                              ),
                              TextField(controller: title, decoration: const InputDecoration(labelText: 'Title *')),
                              TextField(controller: issuer, decoration: const InputDecoration(labelText: 'Issuer / Host')),
                              TextField(controller: date, decoration: const InputDecoration(labelText: 'Date (e.g. Nov 2026)')),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                          FilledButton(
                            onPressed: () {
                              if (title.text.trim().isNotEmpty) {
                                setState(() {
                                  _achievements.add({
                                    'id': 'ach-${DateTime.now().millisecondsSinceEpoch}',
                                    'category': category,
                                    'title': title.text.trim(),
                                    'issuer': issuer.text.trim(),
                                    'date': date.text.trim(),
                                  });
                                });
                              }
                              Navigator.pop(ctx);
                            },
                            child: const Text('Add'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add Achievement'),
              ),
            if (_achievements.isEmpty)
              Text('No achievements added yet.', style: TextStyle(color: textMuted))
            else
              ..._achievements.asMap().entries.map((entry) {
                final idx = entry.key;
                final a = entry.value;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text((a['title'] ?? '').toString(),
                      style: TextStyle(fontWeight: FontWeight.w700, color: textMain)),
                  subtitle: Text('${a['category'] ?? ''} · ${a['issuer'] ?? ''} · ${a['date'] ?? ''}'),
                  trailing: (_isEdit && !_publicPreview)
                      ? IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                          onPressed: () => setState(() => _achievements.removeAt(idx)),
                        )
                      : null,
                );
              }),
          ],
        );

      case 7: // 8. Social Links (Opens safely in system browser)
        final entries = [
          ('LinkedIn', _linkedinCtrl),
          ('GitHub', _githubCtrl),
          ('LeetCode', _leetcodeCtrl),
          ('Codeforces', _codeforcesCtrl),
          ('YouTube', _youtubeCtrl),
          ('Instagram', _instagramCtrl),
          ('Website', _websiteCtrl),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final e in entries)
              if (_isEdit && !_publicPreview)
                _field(e.$2, '${e.$1} URL', hint: 'https://...')
              else
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.$1,
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700, color: textMain)),
                  subtitle: Text(
                    e.$2.text.isNotEmpty ? e.$2.text : 'Not linked',
                    style: TextStyle(fontSize: 12, color: textMuted),
                  ),
                  trailing: e.$2.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          onPressed: () => openExternalUrlSafely(context, e.$2.text,
                              label: e.$1),
                        )
                      : null,
                ),
          ],
        );

      case 8: // 9. Career & Resume
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _resumeFileName ?? 'Resume PDF',
                  style: TextStyle(fontWeight: FontWeight.w700, color: textMain),
                ),
                if ((_resumeUrl ?? '').isNotEmpty &&
                    (!_publicPreview || _allowResumeDownload)) ...[
                  OutlinedButton.icon(
                    onPressed: () async {
                      final url =
                          await widget.service.buildAuthorizedFileUrl(_resumeUrl!);
                      if (context.mounted) {
                        await openExternalUrlSafely(context, url,
                            label: 'Resume');
                      }
                    },
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                    label: const Text('Open PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final url =
                          await widget.service.buildAuthorizedFileUrl(_resumeUrl!);
                      if (context.mounted) {
                        await downloadCampusFileSafely(
                          context,
                          widget.service.dio,
                          url,
                          fileName: _resumeFileName ?? 'student-resume.pdf',
                        );
                      }
                    },
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text('Download'),
                  ),
                ],
                if (!_publicPreview)
                  FilledButton.tonalIcon(
                    onPressed: () =>
                        _uploadAsset('student_resume', pdfOnly: true),
                    icon: const Icon(Icons.upload_file_rounded, size: 16),
                    label: const Text('Upload PDF'),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (_isEdit && !_publicPreview)
              DropdownButtonFormField<String>(
                initialValue: const [
                  'OPEN_TO_OPPORTUNITIES',
                  'LOOKING_FOR_INTERNSHIP',
                  'LOOKING_FOR_FULLTIME',
                  'NOT_LOOKING',
                ].contains(_availability)
                    ? _availability
                    : 'OPEN_TO_OPPORTUNITIES',
                decoration: const InputDecoration(labelText: 'Career Availability'),
                items: const [
                  DropdownMenuItem(
                      value: 'OPEN_TO_OPPORTUNITIES',
                      child: Text('Open to Opportunities')),
                  DropdownMenuItem(
                      value: 'LOOKING_FOR_INTERNSHIP',
                      child: Text('Looking for Internship')),
                  DropdownMenuItem(
                      value: 'LOOKING_FOR_FULLTIME',
                      child: Text('Looking for Full-Time')),
                  DropdownMenuItem(
                      value: 'NOT_LOOKING', child: Text('Not Actively Looking')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _availability = v);
                },
              )
            else
              Text('Availability: $_availability',
                  style: TextStyle(fontSize: 12.5, color: textMuted)),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'CAREER INTERESTS',
                  style: TextStyle(
                      fontSize: 10.5, fontWeight: FontWeight.w800, color: textMuted),
                ),
                const Spacer(),
                if (_isEdit && !_publicPreview)
                  TextButton.icon(
                    onPressed: () async {
                      final ctrl = TextEditingController();
                      await showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Add Career Interest'),
                          content: TextField(
                            controller: ctrl,
                            decoration: const InputDecoration(
                                hintText: 'e.g. AI/ML Engineering, Backend Systems'),
                          ),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Cancel')),
                            FilledButton(
                              onPressed: () {
                                if (ctrl.text.trim().isNotEmpty) {
                                  setState(() {
                                    _careerInterests = [
                                      ..._careerInterests,
                                      ctrl.text.trim(),
                                    ];
                                  });
                                }
                                Navigator.pop(ctx);
                              },
                              child: const Text('Add'),
                            ),
                          ],
                        ),
                      );
                    },
                    icon: const Icon(Icons.add_rounded, size: 15),
                    label: const Text('Add Interest'),
                  ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _careerInterests.isEmpty
                  ? [
                      Text('No career interests added yet.',
                          style: TextStyle(fontSize: 12, color: textMuted))
                    ]
                  : _careerInterests.asMap().entries.map((entry) {
                      return InputChip(
                        label: Text(entry.value, style: const TextStyle(fontSize: 11.5)),
                        onDeleted: (_isEdit && !_publicPreview)
                            ? () => setState(() => _careerInterests.removeAt(entry.key))
                            : null,
                      );
                    }).toList(),
            ),
          ],
        );

      case 9: // 10. Privacy & Security
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _profileVisibility,
              decoration:
                  const InputDecoration(labelText: 'Profile Visibility'),
              items: const [
                DropdownMenuItem(value: 'PUBLIC', child: Text('Public')),
                DropdownMenuItem(value: 'CAMPUS_ONLY', child: Text('Campus Only')),
                DropdownMenuItem(value: 'PRIVATE', child: Text('Private')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _profileVisibility = v);
              },
            ),
            SwitchListTile.adaptive(
              title: const Text('Allow Public Preview'),
              value: _allowPublicPreview,
              onChanged: (v) => setState(() => _allowPublicPreview = v),
            ),
            SwitchListTile.adaptive(
              title: const Text('Show Contact Details'),
              value: _showContactDetails,
              onChanged: (v) => setState(() => _showContactDetails = v),
            ),
            SwitchListTile.adaptive(
              title: const Text('Show Street Address'),
              value: _showAddress,
              onChanged: (v) => setState(() => _showAddress = v),
            ),
            SwitchListTile.adaptive(
              title: const Text('Show Academic Details'),
              value: _showAcademicDetails,
              onChanged: (v) => setState(() => _showAcademicDetails = v),
            ),
            SwitchListTile.adaptive(
              title: const Text('Show CGPA Publicly'),
              value: _showCgpa,
              onChanged: (v) => setState(() => _showCgpa = v),
            ),
            SwitchListTile.adaptive(
              title: const Text('Allow Resume Download'),
              value: _allowResumeDownload,
              onChanged: (v) => setState(() => _allowResumeDownload = v),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined, size: 16),
              label: Text(_saving ? 'Saving...' : 'Save Privacy & Security'),
            ),
          ],
        );
    }
  }
}
