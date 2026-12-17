// ============================================================================
// northstar_contract_room_sheet.dart
// Purpose: Interactive contract room UI for managing escrow milestones,
//          deliverable uploads and reviews, Kanban sprint tasks, time logs,
//          disputes, and verified ratings.
// Role in app: Presented as a draggable bottom sheet on compact screens via
//              `openContractRoomSheet`, or embedded inline on wider screens via
//              `NorthstarContractRoomPanel`, reading state from
//              `freelanceServiceProvider` and `authControllerProvider`.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../chat/presentation/screens/campus_chat_screen.dart';
import '../../data/models/freelance_models.dart';
import '../../data/services/freelance_service.dart';
import 'deliverable_attachments_widgets.dart';
import 'northstar_modal_sheet.dart';

/// Opens the contract room in a draggable modal bottom sheet for `contractId`.
void openContractRoomSheet(BuildContext context, String contractId) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      builder: (_, scrollCtrl) => NorthstarContractRoomPanel(
        contractId: contractId,
        scrollController: scrollCtrl,
        isBottomSheet: true,
      ),
    ),
  );
}

/// Full-featured contract workspace panel for milestones, tasks, time logs,
/// and verified reviews.
///
/// Can be rendered either inside a `DraggableScrollableSheet` (`isBottomSheet: true`)
/// or directly inside a card/side-panel container on wider layouts.
class NorthstarContractRoomPanel extends ConsumerStatefulWidget {
  /// Creates a `NorthstarContractRoomPanel` bound to `contractId`.
  const NorthstarContractRoomPanel({
    super.key,
    required this.contractId,
    this.scrollController,
    this.isBottomSheet = false,
  });

  /// Unique ID of the escrow contract to display and manage.
  final String contractId;

  /// Optional external `ScrollController` provided by `DraggableScrollableSheet`.
  final ScrollController? scrollController;

  /// Whether this panel is rendered inside a modal bottom sheet instead of an inline card.
  final bool isBottomSheet;

  /// Creates the mutable state for `NorthstarContractRoomPanel`.
  @override
  ConsumerState<NorthstarContractRoomPanel> createState() =>
      _NorthstarContractRoomPanelState();
}

class _NorthstarContractRoomPanelState
    extends ConsumerState<NorthstarContractRoomPanel> {
  final _taskCtrl = TextEditingController();
  final _timeNoteCtrl = TextEditingController();
  final _timeMinutesCtrl = TextEditingController(text: '60');
  final _reviewCtrl = TextEditingController();
  int _reviewRating = 5;
  String _selectedTab = 'milestones';

  /// Disposes all text controllers owned by this contract room panel.
  @override
  void dispose() {
    _taskCtrl.dispose();
    _timeNoteCtrl.dispose();
    _timeMinutesCtrl.dispose();
    _reviewCtrl.dispose();
    super.dispose();
  }

  /// Shows a brief status `SnackBar` if the widget is still mounted.
  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Opens the deliverable submission dialog for milestone `ms`, allowing the
  /// freelancer to attach notes, external links, and uploaded device media.
  Future<void> _openDeliverableDialog(
    FreelanceService service,
    EscrowMilestoneModel ms,
  ) async {
    final notesCtrl = TextEditingController();
    final linkUrlCtrl = TextEditingController();
    final linkLabelCtrl = TextEditingController();
    final staged = <DeliverableAttachmentItem>[];
    bool uploading = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => NorthstarModalCard(
          title: 'Submit Work · ${ms.title}',
          subtitle:
              'Attach delivery notes, Drive/Figma/GitHub links, or media.',
          icon: Icons.upload_file_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: notesCtrl,
                maxLines: 3,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText:
                      'Summary or paste Drive/Figma/GitHub/YouTube links',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: linkUrlCtrl,
                decoration: northstarFieldDecoration(
                  ctx,
                  labelText: 'Add Drive / Folder / PDF / Audio / Web URL',
                  hintText: 'https://drive.google.com/...',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: linkLabelCtrl,
                      decoration: northstarFieldDecoration(
                        ctx,
                        labelText: 'Link label (optional)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: () {
                      final raw = linkUrlCtrl.text.trim();
                      if (raw.isEmpty) return;
                      // Prepend `https://` when the user omits a URL scheme.
                      final normalized =
                          raw.startsWith('http://') ||
                              raw.startsWith('https://')
                          ? raw
                          : 'https://$raw';
                      final provider = detectDeliverableProvider(normalized);
                      final label = linkLabelCtrl.text.trim().isNotEmpty
                          ? linkLabelCtrl.text.trim()
                          : provider;
                      // Stage the normalized link and clear the input fields.
                      setDialogState(() {
                        staged.add(
                          DeliverableAttachmentItem(
                            name: label,
                            url: normalized,
                            kind: classifyDeliverableKind(label, normalized),
                            provider: provider,
                          ),
                        );
                        linkUrlCtrl.clear();
                        linkLabelCtrl.clear();
                      });
                    },
                    child: const Text('Add Link'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: uploading
                    ? null
                    : () async {
                        // Pick a photo or video from the device and upload it to backend storage.
                        final picked = await ImagePicker().pickMedia();
                        if (picked == null) return;
                        setDialogState(() => uploading = true);
                        final uploaded = await service.uploadFreelanceFile(
                          picked.path,
                          picked.name,
                        );
                        // Add the uploaded file metadata to staged attachments on success.
                        setDialogState(() {
                          uploading = false;
                          if (uploaded != null &&
                              uploaded['fileUrl'] is String) {
                            staged.add(
                              DeliverableAttachmentItem(
                                name:
                                    (uploaded['fileName'] as String?) ??
                                    picked.name,
                                url: uploaded['fileUrl'] as String,
                                mimeType: uploaded['mimeType'] as String?,
                                size: (uploaded['fileSize'] as num?)?.toInt(),
                                kind:
                                    (uploaded['kind'] as String?) ??
                                    classifyDeliverableKind(
                                      picked.name,
                                      uploaded['fileUrl'] as String,
                                    ),
                              ),
                            );
                          }
                        });
                      },
                icon: uploading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_file_rounded, size: 17),
                label: Text(
                  uploading
                      ? 'Uploading...'
                      : 'Upload Photo / Video from Device',
                ),
              ),
              if (staged.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (int i = 0; i < staged.length; i++)
                      InputChip(
                        label: Text(
                          staged[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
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
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: uploading
                  ? null
                  : () async {
                      final rawNotes = notesCtrl.text.trim();
                      // Require either meaningful notes or at least one staged link/file.
                      if (rawNotes.length < 2 && staged.isEmpty) {
                        _showSnack(
                          'Add deliverable notes, a link, or an uploaded file.',
                        );
                        return;
                      }
                      // Fall back to an auto-generated summary when only attachments were provided.
                      final notes = rawNotes.length >= 2
                          ? rawNotes
                          : 'Submitted ${staged.length} deliverable item(s).';
                      Navigator.pop(ctx);
                      final err = await service.submitMilestoneDeliverable(
                        ms.id,
                        notes,
                        fileRefs: staged.map((e) => e.toJson()).toList(),
                      );
                      _showSnack(
                        err ?? 'Deliverable submitted for client sign-off.',
                      );
                    },
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    notesCtrl.dispose();
    linkUrlCtrl.dispose();
    linkLabelCtrl.dispose();
  }

  /// Opens a modal dialog to escalate an escrow dispute for `contract` to
  /// marketplace governance with a reason and supporting evidence notes.
  Future<void> _openDisputeDialog(
    FreelanceService service,
    EscrowContractModel contract,
  ) async {
    final reasonCtrl = TextEditingController();
    final evidenceCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => NorthstarModalCard(
        title: 'File Escrow Dispute',
        subtitle:
            'Escalate a milestone blocker with evidence for admin resolution.',
        icon: Icons.gavel_rounded,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: reasonCtrl,
              decoration: northstarFieldDecoration(ctx, labelText: 'Reason'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: evidenceCtrl,
              maxLines: 3,
              decoration: northstarFieldDecoration(
                ctx,
                labelText: 'Evidence & timeline notes',
              ),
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
              if (reasonCtrl.text.trim().length < 4 ||
                  evidenceCtrl.text.trim().length < 5) {
                _showSnack('Provide dispute reason and evidence notes.');
                return;
              }
              Navigator.pop(ctx);
              final err = await service.openContractDispute(
                contract.id,
                reasonCtrl.text,
                evidenceCtrl.text,
              );
              _showSnack(err ?? 'Dispute escalated to Marketplace Governance.');
            },
            child: const Text('Escalate'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    evidenceCtrl.dispose();
  }

  /// Builds the contract header, tab bar, and active section content (`milestones`,
  /// `tasks`, `time`, or `review`).
  @override
  Widget build(BuildContext context) {
    final service = ref.watch(freelanceServiceProvider);
    final contract = service.contracts
        .where((c) => c.id == widget.contractId)
        .firstOrNull;
    // Fallback state if the contract has not loaded yet or was removed.
    if (contract == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('Contract record is unavailable.')),
      );
    }

    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    // Avoid reading `authControllerProvider` inside widget tests where it may not be initialized,
    // and determine whether the current viewer acts as client or freelancer for this contract.
    final isTestEnv = WidgetsBinding.instance.runtimeType.toString().contains(
      'Test',
    );
    final authUserId = isTestEnv
        ? null
        : ref.watch(authControllerProvider).valueOrNull?.id;
    final isClientMode = (authUserId != null && contract.clientId != null)
        ? contract.clientId == authUserId
        : service.activeWorkspaceMode == 'CLIENT';
    final isFreelancerParty =
        (authUserId != null && contract.freelancerId != null)
        ? contract.freelancerId == authUserId
        : !isClientMode;

    // Style the outer container as a modal sheet on mobile or a bordered card inline.
    return Container(
      decoration: BoxDecoration(
        color: widget.isBottomSheet ? AppColors.bg(context) : card,
        borderRadius: widget.isBottomSheet
            ? const BorderRadius.vertical(top: Radius.circular(28))
            : BorderRadius.circular(22),
        border: widget.isBottomSheet ? null : Border.all(color: border),
      ),
      child: ListView(
        controller: widget.scrollController,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          // Drag handle indicator shown only when presented as a bottom sheet.
          if (widget.isBottomSheet)
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          // Contract category/status pill paired with total escrow amount.
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pastelPeriwinkle(context),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${contract.category} · ${contract.status}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '₹${contract.totalAmount}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            contract.title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: textMain,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Client: ${contract.clientName} · Specialist: ${contract.freelancerName}',
            style: TextStyle(fontSize: 12, color: textMuted),
          ),
          const SizedBox(height: 10),
          // Quick actions: open contract chat thread, show settled badge, or file a dispute.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CampusChatScreen(
                        initialChannelId: contract.chatChannelId,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.forum_outlined, size: 16),
                label: const Text('Open Contract Chat'),
              ),
              if (contract.status == 'COMPLETED')
                const Chip(
                  avatar: Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: AppColors.success,
                  ),
                  label: Text(
                    'Settled & Completed',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                )
              else if (contract.status != 'CANCELLED')
                OutlinedButton.icon(
                  onPressed: () => _openDisputeDialog(service, contract),
                  icon: const Icon(Icons.gavel_rounded, size: 15),
                  label: const Text('Dispute'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          // Horizontal section switcher across Milestones, Kanban Tasks, Time Logs, and Review.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final t in const [
                  ('milestones', 'Milestones'),
                  ('tasks', 'Kanban Tasks'),
                  ('time', 'Time Logs'),
                  ('review', 'Review'),
                ]) ...[
                  ChoiceChip(
                    label: Text(t.$2),
                    selected: _selectedTab == t.$1,
                    onSelected: (_) => setState(() => _selectedTab = t.$1),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          // --- Section 1: Escrow Milestones & Deliverable Workflow ---
          if (_selectedTab == 'milestones') ...[
            if (contract.milestones.isEmpty)
              Text(
                'No milestone escrow items found.',
                style: TextStyle(fontSize: 12.5, color: textMuted),
              ),
            ...contract.milestones.map((ms) {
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
                        Icon(
                          ms.isCompleted
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 18,
                          color: ms.isCompleted ? AppColors.success : textMuted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ms.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: textMain,
                            ),
                          ),
                        ),
                        Text(
                          '₹${ms.amount}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: textMain,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Status: ${ms.status}',
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                    const SizedBox(height: 10),
                    // Role- and status-gated milestone state transition buttons.
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // Client/agency funds an unpaid milestone into sandbox escrow.
                        if ((ms.status == 'CREATED' ||
                                ms.status == 'FUNDING_PENDING') &&
                            (isClientMode ||
                                service.activeWorkspaceMode == 'AGENCY'))
                          FilledButton(
                            onPressed: () async {
                              final err = await service.fundMilestoneSandbox(
                                ms.id,
                                'RAZORPAY_ROUTE',
                              );
                              _showSnack(
                                err ?? 'Escrow funded & captured via Sandbox.',
                              );
                            },
                            child: const Text('Fund Escrow'),
                          ),
                        // Freelancer moves a funded milestone to IN_PROGRESS.
                        if (ms.status == 'FUNDED' && isFreelancerParty)
                          OutlinedButton(
                            onPressed: () async {
                              final err = await service.startMilestoneWork(
                                ms.id,
                              );
                              _showSnack(
                                err ?? 'Milestone moved to IN_PROGRESS.',
                              );
                            },
                            child: const Text('Start Work'),
                          ),
                        // Freelancer submits work when funded, in progress, or after revision request.
                        if ((ms.status == 'FUNDED' ||
                                ms.status == 'IN_PROGRESS' ||
                                ms.status == 'REVISION_REQUESTED') &&
                            isFreelancerParty)
                          FilledButton.tonal(
                            onPressed: () =>
                                _openDeliverableDialog(service, ms),
                            child: const Text('Submit Deliverable'),
                          ),
                        // Client/agency approves submitted deliverables for payout release.
                        if ((ms.status == 'SUBMITTED' ||
                                ms.status == 'UNDER_REVIEW') &&
                            (isClientMode ||
                                service.activeWorkspaceMode == 'AGENCY'))
                          FilledButton(
                            onPressed: () async {
                              final err = await service
                                  .reviewMilestoneDeliverable(ms.id, 'APPROVE');
                              _showSnack(
                                err ?? 'Deliverable approved for release.',
                              );
                            },
                            child: const Text('Approve'),
                          ),
                        // Client/agency requests revisions with feedback on submitted work.
                        if ((ms.status == 'SUBMITTED' ||
                                ms.status == 'UNDER_REVIEW') &&
                            (isClientMode ||
                                service.activeWorkspaceMode == 'AGENCY'))
                          OutlinedButton(
                            onPressed: () async {
                              final err = await service
                                  .reviewMilestoneDeliverable(
                                    ms.id,
                                    'REQUEST_REVISION',
                                    feedback: 'Please refine milestone acceptance items.',
                                  );
                              _showSnack(err ?? 'Revision requested.');
                            },
                            child: const Text('Revision'),
                          ),
                        // Client/agency releases escrow funds once the milestone is approved.
                        if (ms.status == 'APPROVED' &&
                            (isClientMode ||
                                service.activeWorkspaceMode == 'AGENCY'))
                          FilledButton(
                            onPressed: () async {
                              final err = await service.releaseMilestonePayout(
                                ms.id,
                              );
                              _showSnack(
                                err ?? 'Escrow released cleanly to ledger.',
                              );
                            },
                            child: const Text('Release Payout'),
                          ),
                      ],
                    ),
                    // Preview of the most recently submitted deliverable and any client review note.
                    if (ms.deliverables.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppColors.bg(context),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'LATEST SUBMITTED WORK',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                color: textMuted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            DeliverableAttachmentViewer(
                              notes: ms.deliverables.first['notes'] as String?,
                              fileRefs: ms.deliverables.first['fileRefs'],
                            ),
                            if ((ms.deliverables.first['reviewFeedback']
                                        as String?)
                                    ?.trim()
                                    .isNotEmpty ==
                                true) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Client review: ${ms.deliverables.first['reviewFeedback']}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFD97706),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          // --- Section 2: Kanban Sprint Tasks ---
          ] else if (_selectedTab == 'tasks') ...[
            if (contract.status != 'COMPLETED' &&
                contract.status != 'CANCELLED')
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _taskCtrl,
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'Add sprint task...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      if (_taskCtrl.text.trim().isEmpty) return;
                      final title = _taskCtrl.text;
                      _taskCtrl.clear();
                      final err = await service.createContractTask(
                        contract.id,
                        title,
                      );
                      _showSnack(err ?? 'Sprint task created.');
                    },
                    child: const Text('Add'),
                  ),
                ],
              )
            else
              Text(
                'Contract completed — sprint tasks are archived.',
                style: TextStyle(fontSize: 12.5, color: textMuted),
              ),
            const SizedBox(height: 12),
            if (contract.tasks.isEmpty)
              Text(
                'No sprint tasks added yet.',
                style: TextStyle(fontSize: 12.5, color: textMuted),
              ),
            ...contract.tasks.map((task) {
              // Tapping a task chip cycles its status forward through the 4-stage Kanban flow.
              const states = ['TODO', 'IN_PROGRESS', 'REVIEW', 'DONE'];
              final nextIdx = (states.indexOf(task.status) + 1) % states.length;
              final nextStatus = states[nextIdx];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: textMain,
                            ),
                          ),
                          Text(
                            'Priority: ${task.priority}',
                            style: TextStyle(fontSize: 11, color: textMuted),
                          ),
                        ],
                      ),
                    ),
                    ActionChip(
                      label: Text(
                        task.status,
                        style: const TextStyle(fontSize: 11),
                      ),
                      onPressed: () async {
                        final err = await service.updateContractTaskStatus(
                          contract.id,
                          task.id,
                          nextStatus,
                        );
                        _showSnack(err ?? 'Task moved to $nextStatus.');
                      },
                    ),
                  ],
                ),
              );
            }),
          // --- Section 3: Work Session Time Logs ---
          ] else if (_selectedTab == 'time') ...[
            if (contract.status != 'COMPLETED' &&
                contract.status != 'CANCELLED')
              Row(
                children: [
                  SizedBox(
                    width: 90,
                    child: TextField(
                      controller: _timeMinutesCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Mins',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _timeNoteCtrl,
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Session summary',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      // Parse duration with a 60-minute fallback and clamp to 1..1440 mins (24 hours).
                      final mins =
                          int.tryParse(_timeMinutesCtrl.text.trim()) ?? 60;
                      final note = _timeNoteCtrl.text;
                      _timeNoteCtrl.clear();
                      final err = await service.logContractTime(
                        contract.id,
                        mins.clamp(1, 1440),
                        note,
                      );
                      _showSnack(err ?? 'Logged $mins mins.');
                    },
                    child: const Text('Log'),
                  ),
                ],
              )
            else
              Text(
                'Contract completed — time tracking is archived.',
                style: TextStyle(fontSize: 12.5, color: textMuted),
              ),
            const SizedBox(height: 12),
            if (contract.timeEntries.isEmpty)
              Text(
                'No tracked work sessions yet.',
                style: TextStyle(fontSize: 12.5, color: textMuted),
              ),
            ...contract.timeEntries.map(
              (t) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.timer_outlined, size: 18),
                title: Text(t.note.isEmpty ? 'Work session' : t.note),
                trailing: Text(
                  '${t.durationMinutes} min',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          // --- Section 4: Verified Contract Star Rating & Review ---
          ] else ...[
            Text(
              'Verified Contract Rating',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: textMain,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: List.generate(5, (i) {
                final star = i + 1;
                return IconButton(
                  onPressed: () => setState(() => _reviewRating = star),
                  icon: Icon(
                    star <= _reviewRating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: const Color(0xFFF59E0B),
                  ),
                );
              }),
            ),
            TextField(
              controller: _reviewCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Write constructive verified feedback...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                // Allow star-only ratings (empty comment) or require at least 5 characters when typed.
                final trimmed = _reviewCtrl.text.trim();
                if (trimmed.isNotEmpty && trimmed.length < 5) {
                  _showSnack(
                    'Write at least 5 characters or leave blank to submit stars.',
                  );
                  return;
                }
                final comment = trimmed.length >= 5
                    ? trimmed
                    : 'Rated $_reviewRating/5 stars for verified contract delivery.';
                _reviewCtrl.clear();
                final err = await service.submitContractReview(
                  contract.id,
                  _reviewRating,
                  comment,
                );
                _showSnack(err ?? 'Review submitted to marketplace ledger.');
              },
              child: const Text('Submit Verified Review'),
            ),
          ],
        ],
      ),
    );
  }
}
