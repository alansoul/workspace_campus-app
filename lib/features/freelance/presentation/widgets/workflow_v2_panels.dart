// ============================================================================
// workflow_v2_panels.dart
// Purpose: Unified Freelance V2 workflow panel covering 3-tier Fiverr-style
//          services, escrow-backed service orders, custom offers, portfolio &
//          reputation levels, and AI-assisted copy/proposal drafting.
// Role in app: Embedded inside the Freelance marketplace feature; uses
//              Riverpod (`apiClientProvider`, `authControllerProvider`) to talk
//              to `/freelance/*` and `/finance/*` endpoints and adapts its
//              sub-tab bar between narrow mobile screens and wider viewports.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/network/api_client.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../chat/presentation/widgets/commerce_event_widgets.dart'
    show CircleAvatarWidget;
import 'deliverable_attachments_widgets.dart';
import 'northstar_modal_sheet.dart';

/// Unified Upwork × Fiverr Mobile V2 Panel:
/// Explore Services (3-tier packages + instant order), Service Orders,
/// Portfolio & Reputation Levels, Paid Consultations, Gateway Status & Workflow AI.
class NorthstarWorkflowV2Panel extends ConsumerStatefulWidget {
  /// Creates the Freelance V2 panel, optionally opening at `initialSubTab`.
  const NorthstarWorkflowV2Panel({super.key, this.initialSubTab = 0});

  /// Zero-based sub-tab index shown when the panel first mounts or updates:
  /// `0` Services, `1` Orders, `2` Custom Offers, `3` Portfolio, `4` AI Copilot.
  final int initialSubTab;

  /// Creates the mutable state managing marketplace data and sub-tab views.
  @override
  ConsumerState<NorthstarWorkflowV2Panel> createState() =>
      _NorthstarWorkflowV2PanelState();
}

/// State for `NorthstarWorkflowV2Panel` that fetches V2 data and builds each sub-tab.
class _NorthstarWorkflowV2PanelState
    extends ConsumerState<NorthstarWorkflowV2Panel> {
  // Brand emerald palette tokens used across CTAs, badges, and active chips.
  static const _emerald = Color(0xFF0F9D68);
  static const _emeraldDeep = Color(0xFF0B7A50);
  static const _emeraldSoft = Color(0xFFDCFCE7);

  // Marketplace categories shared between the browse filter strip and service creation dialog.
  static const _categories = [
    'All',
    'Software & Web Development',
    'Mobile & Cross-Platform',
    'AI, Data Science & Analytics',
    'Design, UI/UX & Branding',
    'Video Editing, Motion & Photography',
    'Writing, Copywriting & Translation',
    'Digital Marketing, SEO & Social Media',
    'Tutoring, Research & Academic Help',
    'Finance, Accounting & Legal Docs',
    'Business Ops, VA & Data Entry',
    'CAD, 3D & Hardware Engineering',
    'Events, Campus Logistics & General Work',
  ];

  late int _subTab = widget.initialSubTab; // 0: Services, 1: Orders, 2: Custom Offers, 3: Portfolio & Level, 4: AI Copilot

  /// Syncs `_subTab` when the parent passes a new `initialSubTab`.
  @override
  void didUpdateWidget(covariant NorthstarWorkflowV2Panel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubTab != oldWidget.initialSubTab) {
      setState(() => _subTab = widget.initialSubTab);
    }
  }

  // Remote marketplace state loaded via `_loadAll`.
  bool _loading = false;
  String _scope = 'GLOBAL';
  String _selectedCategory = 'All';
  List<Map<String, dynamic>> _services = const [];
  List<Map<String, dynamic>> _orders = const [];
  List<Map<String, dynamic>> _offers = const [];
  List<Map<String, dynamic>> _portfolio = const [];
  Map<String, dynamic>? _reputation;
  String _gatewayLabel = 'Sandbox Mode';

  // Local search and AI Copilot form state.
  final _serviceSearchCtrl = TextEditingController();
  final _aiPromptCtrl = TextEditingController();
  String _aiMode = 'SERVICE_COPY';
  String _aiOutput = '';
  bool _aiBusy = false;

  /// Triggers the initial parallel fetch of services, orders, offers, reputation, and portfolio.
  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  /// Disposes text controllers when the panel leaves the widget tree.
  @override
  void dispose() {
    _serviceSearchCtrl.dispose();
    _aiPromptCtrl.dispose();
    super.dispose();
  }

  /// Loads services, orders, custom offers, reputation, payment gateway status,
  /// and the signed-in user's portfolio in parallel.
  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final dio = ref.read(apiClientProvider);
    final userId = ref.read(authControllerProvider).valueOrNull?.id;

    // Wrap each GET so a single endpoint failure returns null instead of failing the whole batch.
    Future<dynamic> safeGet(
      String path, {
      Map<String, dynamic>? queryParameters,
    }) async {
      try {
        final response = await dio.get<dynamic>(
          path,
          queryParameters: queryParameters,
        );
        return response.data;
      } catch (_) {
        return null;
      }
    }

    try {
      // Fetch all V2 panel endpoints concurrently; only request portfolio when signed in.
      final results = await Future.wait<dynamic>([
        safeGet(
          '/freelance/services',
          queryParameters: {
            if (_scope == 'CAMPUS_ONLY') 'scope': 'CAMPUS_ONLY',
          },
        ),
        safeGet('/freelance/service-orders'),
        safeGet('/freelance/reputation/me'),
        safeGet('/finance/gateway-status'),
        safeGet('/freelance/custom-offers'),
        if (userId != null && userId.isNotEmpty)
          safeGet('/freelance/portfolio/$userId'),
      ]);

      // Guard against async completion after widget disposal.
      if (!mounted) return;
      final svcRaw = results[0];
      final ordRaw = results[1];
      final repRaw = results[2];
      final gwRaw = results[3];
      final offRaw = results[4];
      final pfRaw = results.length > 5 ? results[5] : null;

      setState(() {
        if (svcRaw is List) {
          _services = svcRaw.whereType<Map<String, dynamic>>().toList();
        }
        if (ordRaw is List) {
          _orders = ordRaw.whereType<Map<String, dynamic>>().toList();
        }
        if (offRaw is List) {
          _offers = offRaw.whereType<Map<String, dynamic>>().toList();
        }
        if (repRaw is Map<String, dynamic>) {
          _reputation = repRaw;
        }
        // Surface whether Razorpay is configured for LIVE charges or sandbox testing.
        if (gwRaw is Map<String, dynamic>) {
          final rzp = gwRaw['razorpay'];
          final isLive = rzp is Map && rzp['mode'] == 'LIVE';
          _gatewayLabel = isLive
              ? 'Live Gateway Ready'
              : 'Sandbox Payment Mode';
        }
        if (pfRaw is List) {
          _portfolio = pfRaw.whereType<Map<String, dynamic>>().toList();
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Opens a modal dialog for publishing a new 3-tier fixed-price service listing.
  Future<void> _openCreateServiceDialog() async {
    // Seed default tier prices in rupees; converted to minor units (paise) on submit.
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final basicCtrl = TextEditingController(text: '999');
    final stdCtrl = TextEditingController(text: '2999');
    final premCtrl = TextEditingController(text: '6999');
    final customCatCtrl = TextEditingController();
    String cat = _categories[1];
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => NorthstarModalCard(
          title: 'Publish 3-Tier Service',
          subtitle:
              'Offer fixed-price Basic, Standard & Premium tiers cleanly.',
          icon: Icons.storefront_outlined,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Service Title',
                  hintText:
                      'e.g. I will edit your video, design UI, or build an app',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: cat,
                isExpanded: true,
                items: [
                  ..._categories
                      .where((c) => c != 'All')
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text(c, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                  const DropdownMenuItem(
                    value: '__CUSTOM__',
                    child: Text('Other (Enter custom work type)'),
                  ),
                ],
                onChanged: (v) => setDlg(() => cat = v ?? _categories[1]),
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Category (any work type)',
                ),
              ),
              // Reveal free-text category field when the user picks "Other".
              if (cat == '__CUSTOM__') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: customCatCtrl,
                  decoration: northstarFieldDecoration(
                    ctx,
                    labelText: 'Custom category',
                    hintText: 'e.g. Tax Filing, Podcast Editing, CAD',
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Description',
                  hintText: 'Explain deliverables & turnaround...',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: basicCtrl,
                      keyboardType: TextInputType.number,
                      decoration: northstarFieldDecoration(
                        ctx,
                        labelText: 'Basic ₹',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: stdCtrl,
                      keyboardType: TextInputType.number,
                      decoration: northstarFieldDecoration(
                        ctx,
                        labelText: 'Std ₹',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: premCtrl,
                      keyboardType: TextInputType.number,
                      decoration: northstarFieldDecoration(
                        ctx,
                        labelText: 'Pro ₹',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _emerald,
                foregroundColor: Colors.white,
              ),
              onPressed: saving
                  ? null
                  : () async {
                      // Enforce minimum title and description length before calling the API.
                      if (titleCtrl.text.trim().length < 6 ||
                          descCtrl.text.trim().length < 15) {
                        return;
                      }
                      setDlg(() => saving = true);
                      try {
                        final dio = ref.read(apiClientProvider);
                        // Convert rupee inputs to minor currency units (paise) with safe defaults.
                        final b = (int.tryParse(basicCtrl.text) ?? 999) * 100;
                        final s = (int.tryParse(stdCtrl.text) ?? 2999) * 100;
                        final p = (int.tryParse(premCtrl.text) ?? 6999) * 100;
                        final resolvedCategory = cat == '__CUSTOM__'
                            ? (customCatCtrl.text.trim().isEmpty
                                  ? 'Events, Campus Logistics & General Work'
                                  : customCatCtrl.text.trim())
                            : cat;
                        // Create the service with standard BASIC / STANDARD / PREMIUM packages.
                        await dio.post<dynamic>(
                          '/freelance/services',
                          data: {
                            'title': titleCtrl.text.trim(),
                            'category': resolvedCategory,
                            'description': descCtrl.text.trim(),
                            'packages': [
                              {
                                'tier': 'BASIC',
                                'name': 'Basic Starter',
                                'description': 'Core starter deliverable',
                                'priceMinor': b,
                                'deliveryDays': 3,
                                'revisions': 2,
                                'features': ['Core deliverable', '2 revisions'],
                              },
                              {
                                'tier': 'STANDARD',
                                'name': 'Standard Pro',
                                'description': 'Full-featured production build',
                                'priceMinor': s,
                                'deliveryDays': 5,
                                'revisions': 4,
                                'features': ['Complete build', 'Source files'],
                              },
                              {
                                'tier': 'PREMIUM',
                                'name': 'Premium Complete',
                                'description':
                                    'End-to-end solution + deployment',
                                'priceMinor': p,
                                'deliveryDays': 7,
                                'revisions': 6,
                                'features': ['Full integration', 'Deployment'],
                              },
                            ],
                          },
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _loadAll();
                      } finally {
                        if (ctx.mounted) setDlg(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Publishing...' : 'Publish'),
            ),
          ],
        ),
      ),
    );
  }

  /// Places an instant escrow-backed order for `serviceId` at the chosen `tier`
  /// and switches to the Service Orders sub-tab on success.
  Future<void> _orderService(String serviceId, String tier) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.post<dynamic>(
        '/freelance/services/$serviceId/order',
        data: {'packageTier': tier},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Service ordered! Escrow contract & chat created.'),
        ),
      );
      // Reload lists and navigate straight to the Orders tab (index 1).
      await _loadAll();
      setState(() => _subTab = 1);
    } catch (_) {
      // Surface non-fatal order error via SnackBar fallback.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not place service order.')),
      );
    }
  }

  /// Opens a modal dialog to add a new portfolio case study for the signed-in user.
  Future<void> _openAddPortfolioDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final skillsCtrl = TextEditingController(
      text: 'Flutter, NestJS, TypeScript',
    );
    final linkCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => NorthstarModalCard(
          title: 'Add Portfolio Case Study',
          subtitle:
              'Showcase verifiable deliverables, tech stack, and demo links.',
          icon: Icons.folder_special_outlined,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Project Title',
                  hintText: 'e.g. Campus Hostel Billing & Escrow App',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Summary & Impact',
                  hintText: 'What you built and measurable outcome...',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: skillsCtrl,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Skills (comma separated)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: linkCtrl,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Live / GitHub URL (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _emerald,
                foregroundColor: Colors.white,
              ),
              onPressed: saving
                  ? null
                  : () async {
                      if (titleCtrl.text.trim().length < 3 ||
                          descCtrl.text.trim().length < 10) {
                        return;
                      }
                      setDlg(() => saving = true);
                      try {
                        final dio = ref.read(apiClientProvider);
                        // Parse comma-separated skills into a clean non-empty list.
                        await dio.post<dynamic>(
                          '/freelance/portfolio',
                          data: {
                            'title': titleCtrl.text.trim(),
                            'description': descCtrl.text.trim(),
                            'techStack': skillsCtrl.text
                                .split(',')
                                .map((s) => s.trim())
                                .where((s) => s.isNotEmpty)
                                .toList(),
                            if (linkCtrl.text.trim().isNotEmpty)
                              'liveDemoUrl': linkCtrl.text.trim(),
                          },
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _loadAll();
                      } finally {
                        if (ctx.mounted) setDlg(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Project'),
            ),
          ],
        ),
      ),
    );
    // Dispose temporary dialog controllers once the modal closes.
    titleCtrl.dispose();
    descCtrl.dispose();
    skillsCtrl.dispose();
    linkCtrl.dispose();
  }

  /// Prompts the seller for delivery notes and attachment URLs, then marks `orderId` delivered.
  Future<void> _deliverServiceOrder(String orderId) async {
    final noteCtrl = TextEditingController();
    final linkCtrl = TextEditingController();
    final staged = <DeliverableAttachmentItem>[];

    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => NorthstarModalCard(
          title: 'Deliver Service Order',
          subtitle: 'Attach delivery notes, Drive/Figma/GitHub links, or uploaded deliverables.',
          icon: Icons.cloud_done_outlined,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: noteCtrl,
                maxLines: 3,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText:
                      'Delivery note / Drive, Figma, GitHub or media links',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: linkCtrl,
                      decoration: northstarFieldDecoration(
                        ctx,
                        labelText: 'Add Drive / Folder / PDF / Audio URL',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: () {
                      final raw = linkCtrl.text.trim();
                      if (raw.isEmpty) return;
                      // Prepend https:// when the user pastes a bare domain or link.
                      final normalized =
                          raw.startsWith('http://') ||
                              raw.startsWith('https://')
                          ? raw
                          : 'https://$raw';
                      // Infer provider badge (Drive, Figma, GitHub, etc.) and attachment kind.
                      final provider = detectDeliverableProvider(normalized);
                      setDialogState(() {
                        staged.add(
                          DeliverableAttachmentItem(
                            name: provider,
                            url: normalized,
                            kind: classifyDeliverableKind(provider, normalized),
                            provider: provider,
                          ),
                        );
                        linkCtrl.clear();
                      });
                    },
                    child: const Text('Add'),
                  ),
                ],
              ),
              if (staged.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (int i = 0; i < staged.length; i++)
                      InputChip(
                        label: Text(staged[i].name),
                        onDeleted: () =>
                            setDialogState(() => staged.removeAt(i)),
                      ),
                  ],
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _emerald,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Submit Delivery'),
            ),
          ],
        ),
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    linkCtrl.dispose();
    // Abort unless the user confirmed submission and supplied notes or at least one file link.
    if (sent != true || (note.isEmpty && staged.isEmpty)) return;
    try {
      final dio = ref.read(apiClientProvider);
      await dio.post<dynamic>(
        '/freelance/service-orders/$orderId/deliver',
        data: {
          'notes': note.isNotEmpty
              ? note
              : 'Delivered ${staged.length} attachment(s).',
          'files': staged.map((e) => e.toJson()).toList(),
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Deliverable sent! 7-day auto-approve protection active.',
            ),
          ),
        );
      }
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not submit service delivery.')),
        );
      }
    }
  }

  /// Opens a modal dialog to send a direct custom fixed-price offer to a client.
  Future<void> _openCreateCustomOfferDialog() async {
    final recipientCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '3500');
    final daysCtrl = TextEditingController(text: '7');

    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => NorthstarModalCard(
        title: 'Create Custom Offer',
        subtitle: 'Send a custom fixed-price offer directly to a client.',
        icon: Icons.local_offer_outlined,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: recipientCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Client @username, email, name, or User ID',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Offer title',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              maxLines: 3,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Scope & deliverables',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: northstarFieldDecoration(
                      ctx,
                      labelText: 'Price (₹)',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: daysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: northstarFieldDecoration(
                      ctx,
                      labelText: 'Days',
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
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _emerald,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send Offer'),
          ),
        ],
      ),
    );
    final recipient = recipientCtrl.text.trim();
    final title = titleCtrl.text.trim();
    final desc = descCtrl.text.trim();
    final price = int.tryParse(priceCtrl.text.trim()) ?? 3500;
    final days = int.tryParse(daysCtrl.text.trim()) ?? 7;
    recipientCtrl.dispose();
    titleCtrl.dispose();
    descCtrl.dispose();
    priceCtrl.dispose();
    daysCtrl.dispose();
    if (sent != true || recipient.isEmpty || title.isEmpty) return;
    try {
      final dio = ref.read(apiClientProvider);
      // Clamp minimum price (₹100) and delivery days (1) before converting to minor units.
      await dio.post<dynamic>(
        '/freelance/custom-offers',
        data: {
          'recipientId': recipient,
          'title': title,
          'description': desc.isNotEmpty ? desc : title,
          'priceMinor': (price < 100 ? 100 : price) * 100,
          'deliveryDays': days < 1 ? 1 : days,
          'revisions': 2,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Custom offer sent cleanly!')),
        );
      }
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not send custom offer — verify recipient @username, email, or name.',
            ),
          ),
        );
      }
    }
  }

  /// Submits the recipient's `decision` (`'ACCEPT'` or `'DECLINE'`) for `offerId`.
  Future<void> _respondCustomOffer(String offerId, String decision) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.post<dynamic>(
        '/freelance/custom-offers/$offerId/respond',
        data: {'decision': decision},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              decision == 'ACCEPT'
                  ? 'Offer accepted! Escrow contract room created.'
                  : 'Custom offer declined.',
            ),
          ),
        );
      }
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not respond to custom offer.')),
        );
      }
    }
  }

  /// Lets the buyer either approve delivery (`approve == true`, releasing escrow)
  /// or request a revision (`approve == false`) on `orderId`.
  Future<void> _reviewServiceOrder(String orderId, bool approve) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.post<dynamic>(
        '/freelance/service-orders/$orderId/review',
        data: {
          'decision': approve ? 'APPROVE' : 'REQUEST_REVISION',
          if (!approve) 'feedback': 'Please review requested updates.',
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approve
                  ? 'Order approved! Escrow payout released to seller.'
                  : 'Revision requested cleanly.',
            ),
          ),
        );
      }
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update service order status.'),
          ),
        );
      }
    }
  }

  /// Sends `_aiPromptCtrl` to `/freelance/ai/assist` using `_aiMode` and stores the draft.
  Future<void> _runAiAssist() async {
    if (_aiPromptCtrl.text.trim().isEmpty) return;
    setState(() => _aiBusy = true);
    try {
      final dio = ref.read(apiClientProvider);
      final res = await dio.post<dynamic>(
        '/freelance/ai/assist',
        data: {
          'mode': _aiMode,
          'prompt': _aiPromptCtrl.text.trim(),
          'budgetRupees': 5000,
        },
      );
      if (mounted && res.data is Map) {
        setState(() {
          _aiOutput = (res.data as Map)['output']?.toString() ?? '';
        });
      }
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  /// Converts a minor-unit amount (paise) into a rounded Indian Rupee label (e.g. `₹999`).
  String _fmtInr(dynamic minor) {
    final rupees = ((minor is num ? minor.toDouble() : 0.0) / 100).round();
    return '₹$rupees';
  }

  /// Builds the V2 header card, scope/sub-tab navigation, and the active sub-tab body.
  @override
  Widget build(BuildContext context) {
    // Resolve theme-aware surface and typography colors.
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top control card: title + gateway status, New Service CTA, scope toggle, and sub-tabs.
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(20),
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
                          'Services, Portfolio & Workflow AI',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Fiverr-style 3-tier services · $_gatewayLabel',
                          style: TextStyle(fontSize: 11.5, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF14A800),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _openCreateServiceDialog,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('New Service'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Marketplace scope filter (Global vs Campus-only) and manual reload action.
              Row(
                children: [
                  ChoiceChip(
                    label: const Text(
                      'Global',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    selected: _scope == 'GLOBAL',
                    selectedColor: _emeraldSoft,
                    onSelected: (_) {
                      setState(() => _scope = 'GLOBAL');
                      _loadAll();
                    },
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text(
                      'My Campus',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    selected: _scope == 'CAMPUS_ONLY',
                    selectedColor: _emeraldSoft,
                    onSelected: (_) {
                      setState(() => _scope = 'CAMPUS_ONLY');
                      _loadAll();
                    },
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Refresh Marketplace',
                    onPressed: _loadAll,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Responsive sub-tab bar: wrap chips on tablet/desktop (`width >= 760`),
              // or scroll horizontally on narrower phone viewports.
              if (MediaQuery.sizeOf(context).width >= 760)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tab in const [
                      (0, 'Explore Services'),
                      (1, 'Service Orders'),
                      (2, 'Custom Offers'),
                      (3, 'Portfolio & Level'),
                      (4, 'Workflow AI'),
                    ])
                      ChoiceChip(
                        label: Text(
                          tab.$2,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: _subTab == tab.$1
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _subTab == tab.$1 ? _emeraldDeep : textMain,
                          ),
                        ),
                        selected: _subTab == tab.$1,
                        selectedColor: _emeraldSoft,
                        onSelected: (_) => setState(() => _subTab = tab.$1),
                      ),
                  ],
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(right: 20),
                  child: Row(
                    children: [
                      for (final tab in const [
                        (0, 'Explore Services'),
                        (1, 'Service Orders'),
                        (2, 'Custom Offers'),
                        (3, 'Portfolio & Level'),
                        (4, 'Workflow AI'),
                      ]) ...[
                        ChoiceChip(
                          label: Text(
                            tab.$2,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: _subTab == tab.$1
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _subTab == tab.$1
                                  ? _emeraldDeep
                                  : textMain,
                            ),
                          ),
                          selected: _subTab == tab.$1,
                          selectedColor: _emeraldSoft,
                          onSelected: (_) => setState(() => _subTab = tab.$1),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Render loading indicator or the selected sub-tab section.
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_subTab == 0)
          _buildServicesList(card, border, textMain, textMuted)
        else if (_subTab == 1)
          _buildOrdersList(card, border, textMain, textMuted)
        else if (_subTab == 2)
          _buildCustomOffersList(card, border, textMain, textMuted)
        else if (_subTab == 3)
          _buildPortfolioAndLevel(card, border, textMain, textMuted)
        else
          _buildAiCopilot(card, border, textMain, textMuted),
      ],
    );
  }

  /// Builds sub-tab `0`: search bar, category chips, and 3-tier service cards.
  Widget _buildServicesList(
    Color card,
    Color border,
    Color textMain,
    Color textMuted,
  ) {
    // Filter loaded services client-side by selected category and search query.
    final q = _serviceSearchCtrl.text.trim().toLowerCase();
    final filtered = _services.where((svc) {
      if (_selectedCategory != 'All' &&
          (svc['category']?.toString() ?? '') != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return (svc['title']?.toString().toLowerCase() ?? '').contains(q) ||
          (svc['description']?.toString().toLowerCase() ?? '').contains(q) ||
          (svc['category']?.toString().toLowerCase() ?? '').contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live keyword filter input.
        TextField(
          controller: _serviceSearchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: card,
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            hintText:
                'Search Fiverr-style services (e.g., Flutter app, Figma UI)...',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: border),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Horizontal category chip strip.
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, idx) {
              final cat = _categories[idx];
              final active = _selectedCategory == cat;
              return ChoiceChip(
                label: Text(
                  cat,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? Colors.white : textMain,
                  ),
                ),
                selected: active,
                selectedColor: const Color(0xFF18181B),
                onSelected: (_) => setState(() => _selectedCategory = cat),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        // Empty state when no services match the active category/query.
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.auto_awesome_outlined,
                  size: 32,
                  color: _emerald,
                ),
                const SizedBox(height: 8),
                Text(
                  'No services published in this category yet',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: textMain,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Be the first specialist to publish a 3-tier service listing with instant package checkout.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: textMuted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _emerald,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _openCreateServiceDialog,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Publish First Service'),
                ),
              ],
            ),
          )
        else
          ...filtered.map((svc) {
            final seller = svc['seller'] is Map
                ? svc['seller'] as Map
                : const {};
            final packages = (svc['packages'] is List)
                ? (svc['packages'] as List).whereType<Map>().toList()
                : <Map>[];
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
                      CircleAvatarWidget(
                        avatarUrl: seller['avatarUrl']?.toString(),
                        name: seller['fullName']?.toString() ?? 'Seller',
                        size: 34,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              svc['title']?.toString() ?? 'Service',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: textMain,
                              ),
                            ),
                            Text(
                              '${seller['fullName'] ?? 'Specialist'} · ${svc['category'] ?? 'General'}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _emeraldSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'From ${_fmtInr(svc['startingPriceMinor'])}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _emeraldDeep,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    svc['description']?.toString() ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: textMuted),
                  ),
                  const SizedBox(height: 10),
                  // Instant-order buttons for each package tier (BASIC / STANDARD / PREMIUM).
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: packages.map((pkg) {
                      final tier = pkg['tier']?.toString() ?? 'BASIC';
                      final days = pkg['deliveryDays'] ?? 3;
                      return OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _emeraldDeep,
                          side: const BorderSide(color: _emerald),
                        ),
                        onPressed: () =>
                            _orderService(svc['id'].toString(), tier),
                        child: Text(
                          'Order $tier · ${_fmtInr(pkg['priceMinor'])} · ${days}d',
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  /// Builds sub-tab `1`: escrow-backed service orders with delivery & buyer review actions.
  Widget _buildOrdersList(
    Color card,
    Color border,
    Color textMain,
    Color textMuted,
  ) {
    final currentUserId = ref.read(authControllerProvider).valueOrNull?.id;
    if (_orders.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border),
        ),
        child: Text(
          'No service orders yet. Order a service package to create an escrow-backed order.',
          style: TextStyle(color: textMuted, fontSize: 13),
        ),
      );
    }
    return Column(
      children: _orders.map((ord) {
        final svc = ord['service'] is Map ? ord['service'] as Map : const {};
        final status = ord['status']?.toString() ?? '';
        // Determine the current user's role on this order to gate seller/buyer buttons.
        final isSeller =
            currentUserId != null && ord['sellerId'] == currentUserId;
        final isBuyer =
            currentUserId != null && ord['buyerId'] == currentUserId;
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          svc['title']?.toString() ?? 'Service Order',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${ord['packageTier']} · $status · ${ord['deliveryDays']}d delivery',
                          style: TextStyle(fontSize: 11.5, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _fmtInr(ord['totalMinor']),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _emerald,
                    ),
                  ),
                ],
              ),
              // Render submitted delivery notes and attached file chips when present.
              if ((ord['deliveryNotes']?.toString().trim().isNotEmpty ??
                      false) ||
                  (ord['deliveryFilesJson'] is List &&
                      (ord['deliveryFilesJson'] as List).isNotEmpty)) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.bg(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  child: DeliverableAttachmentViewer(
                    notes: ord['deliveryNotes']?.toString(),
                    fileRefs: ord['deliveryFilesJson'],
                  ),
                ),
              ],
              // Show role-specific workflow actions: seller delivers, buyer approves or requests revision.
              if ((isSeller &&
                      status != 'DELIVERED' &&
                      status != 'COMPLETED') ||
                  (isBuyer && status == 'DELIVERED')) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    if (isSeller &&
                        status != 'DELIVERED' &&
                        status != 'COMPLETED')
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _emerald,
                          foregroundColor: Colors.white,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () =>
                            _deliverServiceOrder(ord['id'].toString()),
                        child: const Text('Deliver Work'),
                      ),
                    if (isBuyer && status == 'DELIVERED') ...[
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _emerald,
                          foregroundColor: Colors.white,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () =>
                            _reviewServiceOrder(ord['id'].toString(), true),
                        child: const Text('Approve & Release'),
                      ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () =>
                            _reviewServiceOrder(ord['id'].toString(), false),
                        child: const Text('Request Revision'),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  /// Builds sub-tab `3`: Northstar reputation metrics card and portfolio case studies.
  Widget _buildPortfolioAndLevel(
    Color card,
    Color border,
    Color textMain,
    Color textMuted,
  ) {
    final rep = _reputation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Reputation summary card (level badge, reliability %, completed count, rating).
        if (rep != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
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
                        'Northstar Level: ${rep['levelLabel'] ?? 'Newcomer'}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: _emerald,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Reliability ${rep['reliabilityScore'] ?? 0}% · ${rep['completedProjects'] ?? 0} completed · ${rep['averageRating'] ?? 0} ★',
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _emerald,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _openAddPortfolioDialog,
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Add Project'),
                ),
              ],
            ),
          ),
        // Empty portfolio prompt or list of saved case-study cards.
        if (_portfolio.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                Text(
                  'No portfolio projects added yet. Showcase real case studies so clients trust & hire you faster.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: textMuted, fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _emeraldDeep,
                    side: const BorderSide(color: _emerald),
                  ),
                  onPressed: _openAddPortfolioDialog,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Portfolio Project'),
                ),
              ],
            ),
          )
        else
          ..._portfolio.map(
            (p) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p['title']?.toString() ?? 'Project',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: textMain,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p['description']?.toString() ?? '',
                    style: TextStyle(fontSize: 12, color: textMuted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// Builds sub-tab `4`: Workflow AI Copilot for drafting service copy, jobs, proposals, or milestones.
  Widget _buildAiCopilot(
    Color card,
    Color border,
    Color textMain,
    Color textMuted,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Task mode selector sent as `mode` to `/freelance/ai/assist`.
          DropdownButtonFormField<String>(
            initialValue: _aiMode,
            items: const [
              DropdownMenuItem(
                value: 'SERVICE_COPY',
                child: Text('Generate 3-Tier Service Copy'),
              ),
              DropdownMenuItem(
                value: 'JOB_DESCRIPTION',
                child: Text('Generate Job Description'),
              ),
              DropdownMenuItem(
                value: 'PROPOSAL_DRAFT',
                child: Text('Draft Winning Proposal'),
              ),
              DropdownMenuItem(
                value: 'MILESTONE_PLAN',
                child: Text('Suggest Milestone Plan'),
              ),
            ],
            onChanged: (v) => setState(() => _aiMode = v ?? 'SERVICE_COPY'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _aiPromptCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Describe your project or service idea',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF14A800),
              foregroundColor: Colors.white,
            ),
            onPressed: _aiBusy ? null : _runAiAssist,
            icon: const Icon(Icons.auto_awesome, size: 16),
            label: Text(_aiBusy ? 'Generating...' : 'Generate Draft'),
          ),
          // Generated draft preview box shown once the AI endpoint returns non-empty output.
          if (_aiOutput.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEDF8EB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                _aiOutput,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF18181B),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Builds sub-tab `2`: sent and received custom fixed-price offers with accept/decline actions.
  Widget _buildCustomOffersList(
    Color card,
    Color border,
    Color textMain,
    Color textMuted,
  ) {
    final currentUserId = ref.read(authControllerProvider).valueOrNull?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Section header with total offer count and New Offer dialog trigger.
        Row(
          children: [
            Expanded(
              child: Text(
                'Custom Offers (${_offers.length})',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: textMain,
                ),
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _emerald,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _openCreateCustomOfferDialog,
              icon: const Icon(Icons.handshake_outlined, size: 15),
              label: const Text('New Offer'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_offers.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Text(
              'No custom offers yet. Send a tailored quote using a client @username, email, name, or User ID.',
              style: TextStyle(color: textMuted, fontSize: 13),
            ),
          )
        else
          ..._offers.map((offer) {
            final status = offer['status']?.toString() ?? 'PENDING';
            // Identify whether the signed-in user received this offer to label counterparty & show CTAs.
            final isRecipient =
                currentUserId != null && offer['recipientId'] == currentUserId;
            final senderMap = offer['sender'] is Map
                ? offer['sender'] as Map
                : const {};
            final recipientMap = offer['recipient'] is Map
                ? offer['recipient'] as Map
                : const {};
            final partyLabel = isRecipient
                ? 'From: ${senderMap['fullName'] ?? 'Specialist'}'
                : 'To: ${recipientMap['fullName'] ?? 'Client'}';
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              offer['title']?.toString() ?? 'Custom Offer',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$partyLabel · $status · ${offer['deliveryDays'] ?? 5}d',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _fmtInr(offer['priceMinor']),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: _emerald,
                        ),
                      ),
                    ],
                  ),
                  if ((offer['description']?.toString().trim().isNotEmpty ??
                      false)) ...[
                    const SizedBox(height: 6),
                    Text(
                      offer['description'].toString(),
                      style: TextStyle(fontSize: 12, color: textMuted),
                    ),
                  ],
                  // Only the recipient of a PENDING offer can accept or decline it.
                  if (isRecipient && status == 'PENDING') ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _emerald,
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _respondCustomOffer(
                            offer['id'].toString(),
                            'ACCEPT',
                          ),
                          child: const Text('Accept & Open Contract'),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _respondCustomOffer(
                            offer['id'].toString(),
                            'DECLINE',
                          ),
                          child: const Text('Decline'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }
}
