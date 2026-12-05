import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/network/api_client.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../chat/presentation/widgets/commerce_event_widgets.dart'
    show CircleAvatarWidget;

/// Unified Upwork × Fiverr Mobile V2 Panel:
/// Explore Services (3-tier packages + instant order), Service Orders,
/// Portfolio & Reputation Levels, Paid Consultations, Gateway Status & Workflow AI.
class NorthstarWorkflowV2Panel extends ConsumerStatefulWidget {
  const NorthstarWorkflowV2Panel({super.key});

  @override
  ConsumerState<NorthstarWorkflowV2Panel> createState() =>
      _NorthstarWorkflowV2PanelState();
}

class _NorthstarWorkflowV2PanelState
    extends ConsumerState<NorthstarWorkflowV2Panel> {
  int _subTab = 0; // 0: Services, 1: Orders, 2: Portfolio & Level, 3: AI Copilot
  bool _loading = false;
  List<Map<String, dynamic>> _services = const [];
  List<Map<String, dynamic>> _orders = const [];
  List<Map<String, dynamic>> _portfolio = const [];
  Map<String, dynamic>? _reputation;
  String _gatewayLabel = 'Sandbox Mode';

  final _aiPromptCtrl = TextEditingController();
  String _aiMode = 'SERVICE_COPY';
  String _aiOutput = '';
  bool _aiBusy = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _aiPromptCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final dio = ref.read(apiClientProvider);
    final userId = ref.read(authControllerProvider).valueOrNull?.id;
    Future<dynamic> safeGet(String path) async {
      try {
        final response = await dio.get<dynamic>(path);
        return response.data;
      } catch (_) {
        return null;
      }
    }

    try {
      final results = await Future.wait<dynamic>([
        safeGet('/freelance/services'),
        safeGet('/freelance/service-orders'),
        safeGet('/freelance/reputation/me'),
        safeGet('/finance/gateway-status'),
        if (userId != null && userId.isNotEmpty)
          safeGet('/freelance/portfolio/$userId'),
      ]);

      if (!mounted) return;
      final svcRaw = results[0];
      final ordRaw = results[1];
      final repRaw = results[2];
      final gwRaw = results[3];
      final pfRaw = results.length > 4 ? results[4] : null;

      setState(() {
        if (svcRaw is List) {
          _services = svcRaw.whereType<Map<String, dynamic>>().toList();
        }
        if (ordRaw is List) {
          _orders = ordRaw.whereType<Map<String, dynamic>>().toList();
        }
        if (repRaw is Map<String, dynamic>) {
          _reputation = repRaw;
        }
        if (gwRaw is Map<String, dynamic>) {
          final rzp = gwRaw['razorpay'];
          final isLive = rzp is Map && rzp['mode'] == 'LIVE';
          _gatewayLabel = isLive ? 'Live Gateway Ready' : 'Sandbox Payment Mode';
        }
        if (pfRaw is List) {
          _portfolio = pfRaw.whereType<Map<String, dynamic>>().toList();
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreateServiceDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final basicCtrl = TextEditingController(text: '999');
    final stdCtrl = TextEditingController(text: '2999');
    final premCtrl = TextEditingController(text: '6999');
    String cat = 'Development';
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Publish 3-Tier Service'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Service Title',
                    hintText: 'I will build a Flutter or Next.js app',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: cat,
                  items: const [
                    'Development',
                    'Design',
                    'AI & Automation',
                    'Writing',
                    'Video & Animation',
                    'Consulting',
                  ]
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setDlg(() => cat = v ?? 'Development'),
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Explain deliverables & turnaround...',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: basicCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Basic ₹'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: stdCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Std ₹'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: premCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Pro ₹'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (titleCtrl.text.trim().length < 6 ||
                          descCtrl.text.trim().length < 15) {
                        return;
                      }
                      setDlg(() => saving = true);
                      try {
                        final dio = ref.read(apiClientProvider);
                        final b = (int.tryParse(basicCtrl.text) ?? 999) * 100;
                        final s = (int.tryParse(stdCtrl.text) ?? 2999) * 100;
                        final p = (int.tryParse(premCtrl.text) ?? 6999) * 100;
                        await dio.post<dynamic>(
                          '/freelance/services',
                          data: {
                            'title': titleCtrl.text.trim(),
                            'category': cat,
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
                                'description': 'End-to-end solution + deployment',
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
      await _loadAll();
      setState(() => _subTab = 1);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not place service order.')),
      );
    }
  }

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

  String _fmtInr(dynamic minor) {
    final rupees = ((minor is num ? minor.toDouble() : 0.0) / 100).round();
    return '₹$rupees';
  }

  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final tab in const [
                      (0, 'Explore Services'),
                      (1, 'Service Orders'),
                      (2, 'Portfolio & Level'),
                      (3, 'Workflow AI'),
                    ]) ...[
                      ChoiceChip(
                        label: Text(tab.$2, style: const TextStyle(fontSize: 12)),
                        selected: _subTab == tab.$1,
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
          _buildPortfolioAndLevel(card, border, textMain, textMuted)
        else
          _buildAiCopilot(card, border, textMain, textMuted),
      ],
    );
  }

  Widget _buildServicesList(
    Color card,
    Color border,
    Color textMain,
    Color textMuted,
  ) {
    if (_services.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border),
        ),
        child: Text(
          'No services published yet. Tap "New Service" above to publish your first 3-tier package!',
          style: TextStyle(color: textMuted, fontSize: 13),
        ),
      );
    }

    return Column(
      children: _services.map((svc) {
        final seller = svc['seller'] is Map ? svc['seller'] as Map : const {};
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
                          style: TextStyle(fontSize: 11.5, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'From ${_fmtInr(svc['startingPriceMinor'])}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF14A800),
                      fontSize: 13.5,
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
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: packages.map((pkg) {
                  final tier = pkg['tier']?.toString() ?? 'BASIC';
                  return OutlinedButton(
                    onPressed: () =>
                        _orderService(svc['id'].toString(), tier),
                    child: Text('Order $tier (${_fmtInr(pkg['priceMinor'])})'),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildOrdersList(
    Color card,
    Color border,
    Color textMain,
    Color textMuted,
  ) {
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
        return Container(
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
                      svc['title']?.toString() ?? 'Service Order',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${ord['packageTier']} · ${ord['status']} · ${ord['deliveryDays']}d delivery',
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                  ],
                ),
              ),
              Text(
                _fmtInr(ord['totalMinor']),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF14A800),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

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
        if (rep != null)
          Container(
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
                Text(
                  'Northstar Level: ${rep['levelLabel'] ?? 'Newcomer'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: Color(0xFF14A800),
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
        if (_portfolio.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Text(
              'No portfolio projects added yet.',
              style: TextStyle(color: textMuted, fontSize: 12.5),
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
                style: const TextStyle(fontSize: 12.5, color: Color(0xFF18181B)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
