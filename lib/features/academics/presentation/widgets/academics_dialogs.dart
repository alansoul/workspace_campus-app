import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/device_file_picker_helper.dart';
import '../../data/models/academics_models.dart';
import '../../data/services/academics_service.dart';

Future<void> _showFormDialog({
  required BuildContext context,
  required String title,
  required String submitLabel,
  required Widget Function(BuildContext ctx, void Function(VoidCallback) setState)
      bodyBuilder,
  required Future<String?> Function() onSubmit,
  VoidCallback? onSuccess,
}) async {
  bool saving = false;
  String? error;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final textMain = AppColors.textMain(ctx);
        final border = AppColors.cardBorder(ctx);
        final isDark = AppColors.isDark(ctx);
        return AlertDialog(
          backgroundColor: AppColors.card(ctx),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(color: border),
          ),
          titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
          contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 8),
          actionsPadding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.pastelPeriwinkle(ctx),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: AppColors.pastelHighlightInk(ctx),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                    letterSpacing: -0.3,
                    color: textMain,
                  ),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  bodyBuilder(ctx, setDialogState),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF450A0A)
                            : const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        error!,
                        style: const TextStyle(color: AppColors.error, fontSize: 12),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textMuted(ctx),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.pastelHighlightInk(ctx),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() {
                        saving = true;
                        error = null;
                      });
                      final err = await onSubmit();
                      if (!ctx.mounted) return;
                      if (err == null) {
                        Navigator.of(ctx).pop();
                        onSuccess?.call();
                      } else {
                        setDialogState(() {
                          saving = false;
                          error = err;
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(submitLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> showCreateNoticeDialog(
  BuildContext context,
  AcademicsService service, {
  VoidCallback? onSuccess,
}) async {
  final titleCtrl = TextEditingController();
  final summaryCtrl = TextEditingController();
  String category = 'Academic';
  bool isImportant = false;

  await _showFormDialog(
    context: context,
    title: 'Post Campus Notice',
    submitLabel: 'Publish',
    onSuccess: onSuccess,
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Notice headline',
            hintText: 'e.g. Lab Evaluation Schedule',
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: category,
          items: const [
            DropdownMenuItem(value: 'Academic', child: Text('Academic')),
            DropdownMenuItem(value: 'Exam', child: Text('Exam')),
            DropdownMenuItem(value: 'Event', child: Text('Event')),
            DropdownMenuItem(value: 'Hostel', child: Text('Hostel')),
          ],
          onChanged: (v) {
            if (v != null) setState(() => category = v);
          },
          decoration: const InputDecoration(labelText: 'Category'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: summaryCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Details',
            hintText: 'Dates, room number, and instructions...',
          ),
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: isImportant,
          onChanged: (v) => setState(() => isImportant = v),
          title: const Text('Mark as high priority', style: TextStyle(fontSize: 13)),
        ),
      ],
    ),
    onSubmit: () async {
      if (titleCtrl.text.trim().isEmpty || summaryCtrl.text.trim().isEmpty) {
        return 'Enter headline and details.';
      }
      return service.createNotice(
        title: titleCtrl.text,
        summary: summaryCtrl.text,
        category: category,
        isImportant: isImportant,
      );
    },
  );
  titleCtrl.dispose();
  summaryCtrl.dispose();
}

Future<void> showAddTimetableSlotDialog(
  BuildContext context,
  AcademicsService service,
) async {
  String day = 'Monday';
  String type = 'Theory';
  final subjectCtrl = TextEditingController();
  final startCtrl = TextEditingController(text: '09:00');
  final endCtrl = TextEditingController(text: '09:55');
  final roomCtrl = TextEditingController(text: service.roomNo);
  final facultyCtrl = TextEditingController();

  await _showFormDialog(
    context: context,
    title: 'Add Timetable Class Slot',
    submitLabel: 'Save Slot',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: day,
          items: const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday']
              .map((d) => DropdownMenuItem(value: d, child: Text(d)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => day = v);
          },
          decoration: const InputDecoration(labelText: 'Day'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: subjectCtrl,
          decoration: const InputDecoration(labelText: 'Subject Name'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: startCtrl,
                decoration: const InputDecoration(labelText: 'Start (e.g. 10:00)'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: endCtrl,
                decoration: const InputDecoration(labelText: 'End (e.g. 10:55)'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: type,
          items: const ['Theory', 'Practical', 'Tutorial']
              .map((t) => DropdownMenuItem(value: t, child: Text(t)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => type = v);
          },
          decoration: const InputDecoration(labelText: 'Class Type'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: roomCtrl,
          decoration: const InputDecoration(labelText: 'Room / Lab'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: facultyCtrl,
          decoration: const InputDecoration(labelText: 'Faculty Name'),
        ),
      ],
    ),
    onSubmit: () async {
      if (subjectCtrl.text.trim().isEmpty) return 'Enter subject name.';
      return service.addTimetableSlot(
        dayName: day,
        subjectName: subjectCtrl.text,
        startTime: startCtrl.text,
        endTime: endCtrl.text,
        type: type,
        room: roomCtrl.text,
        faculty: facultyCtrl.text,
      );
    },
  );
  subjectCtrl.dispose();
  startCtrl.dispose();
  endCtrl.dispose();
  roomCtrl.dispose();
  facultyCtrl.dispose();
}

Future<void> showAdjustAttendanceDialog(
  BuildContext context,
  AcademicsService service, {
  AttendanceSubjectModel? existing,
}) async {
  final subjectCtrl = TextEditingController(text: existing?.subject ?? '');
  final attendedCtrl = TextEditingController(
    text: (existing?.attended ?? 0).toString(),
  );
  final totalCtrl = TextEditingController(
    text: (existing?.totalClasses ?? 0).toString(),
  );

  await _showFormDialog(
    context: context,
    title: existing == null ? 'Track Course Attendance' : 'Adjust Attendance',
    submitLabel: 'Save',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: subjectCtrl,
          readOnly: existing != null,
          decoration: const InputDecoration(labelText: 'Course / Subject Name'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: attendedCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Attended'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: totalCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Total Held'),
              ),
            ),
          ],
        ),
      ],
    ),
    onSubmit: () async {
      if (subjectCtrl.text.trim().isEmpty) return 'Enter subject name.';
      final att = int.tryParse(attendedCtrl.text.trim()) ?? -1;
      final tot = int.tryParse(totalCtrl.text.trim()) ?? -1;
      if (att < 0 || tot < 0 || att > tot) {
        return 'Enter valid attended <= total counts.';
      }
      return service.adjustAttendance(
        subjectName: subjectCtrl.text,
        attended: att,
        total: tot,
      );
    },
  );
  subjectCtrl.dispose();
  attendedCtrl.dispose();
  totalCtrl.dispose();
}

Future<void> showCreateAssignmentDialog(
  BuildContext context,
  AcademicsService service,
) async {
  final titleCtrl = TextEditingController();
  final subjectCtrl = TextEditingController();
  final dueCtrl = TextEditingController(text: 'Next Friday');
  final descCtrl = TextEditingController();
  String priority = 'Medium';

  await _showFormDialog(
    context: context,
    title: 'New Coursework Assignment',
    submitLabel: 'Save Assignment',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(labelText: 'Assignment Title'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: subjectCtrl,
          decoration: const InputDecoration(labelText: 'Subject'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: dueCtrl,
                decoration: const InputDecoration(labelText: 'Due Date'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: priority,
                items: const ['High', 'Medium', 'Low']
                    .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => priority = v);
                },
                decoration: const InputDecoration(labelText: 'Priority'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: descCtrl,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Instructions (optional)'),
        ),
      ],
    ),
    onSubmit: () async {
      if (titleCtrl.text.trim().isEmpty || subjectCtrl.text.trim().isEmpty) {
        return 'Enter assignment title and subject.';
      }
      return service.createAssignment(
        title: titleCtrl.text,
        subject: subjectCtrl.text,
        dueDate: dueCtrl.text,
        priority: priority,
        description: descCtrl.text,
      );
    },
  );
  titleCtrl.dispose();
  subjectCtrl.dispose();
  dueCtrl.dispose();
  descCtrl.dispose();
}

Future<void> showCreatePracticalDialog(
  BuildContext context,
  AcademicsService service,
) async {
  final titleCtrl = TextEditingController();
  final subjectCtrl = TextEditingController();
  final labCtrl = TextEditingController(text: 'CS Lab 2');
  final facultyCtrl = TextEditingController(text: 'Course Instructor');
  final dueCtrl = TextEditingController(text: 'Due in 5 days');
  DateTime selectedDate = DateTime.now().add(const Duration(days: 5));
  String dueDateStr = selectedDate.toIso8601String().split('T').first;

  await _showFormDialog(
    context: context,
    title: 'Add Lab Practical',
    submitLabel: 'Add Lab',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(labelText: 'Experiment Title'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: subjectCtrl,
          decoration: const InputDecoration(labelText: 'Subject'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: labCtrl,
                decoration: const InputDecoration(labelText: 'Lab Room'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: facultyCtrl,
                decoration: const InputDecoration(labelText: 'Faculty'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final picked = await showDatePicker(
              context: ctx,
              initialDate: selectedDate,
              firstDate: DateTime(2024),
              lastDate: DateTime(2032),
            );
            if (picked != null) {
              setState(() {
                selectedDate = picked;
                dueDateStr = picked.toIso8601String().split('T').first;
              });
            }
          },
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Submission Due Date',
              suffixIcon: Icon(Icons.calendar_today_rounded, size: 17),
            ),
            child: Text(dueDateStr, style: const TextStyle(fontSize: 13.5)),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: dueCtrl,
          decoration: const InputDecoration(labelText: 'Timing / Record Note'),
        ),
      ],
    ),
    onSubmit: () async {
      if (titleCtrl.text.trim().isEmpty || subjectCtrl.text.trim().isEmpty) {
        return 'Enter experiment title and subject.';
      }
      return service.createPractical(
        title: titleCtrl.text,
        subject: subjectCtrl.text,
        labName: labCtrl.text,
        faculty: facultyCtrl.text,
        dueInDaysText: dueCtrl.text.trim().isEmpty
            ? 'Due $dueDateStr'
            : dueCtrl.text,
        dueDateStr: dueDateStr,
      );
    },
  );
  titleCtrl.dispose();
  subjectCtrl.dispose();
  labCtrl.dispose();
  facultyCtrl.dispose();
  dueCtrl.dispose();
}

Future<void> showCreateExamDialog(
  BuildContext context,
  AcademicsService service,
) async {
  final titleCtrl = TextEditingController();
  final subjectCtrl = TextEditingController();
  final dateCtrl = TextEditingController(text: 'Dec 18, 2026');
  final timeCtrl = TextEditingController(text: '10:00 AM');
  final roomCtrl = TextEditingController(text: 'Exam Hall A');
  final syllabusCtrl = TextEditingController();
  String type = 'Mid-Sem';

  await _showFormDialog(
    context: context,
    title: 'Schedule Exam',
    submitLabel: 'Save Exam',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(labelText: 'Exam Title'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: subjectCtrl,
          decoration: const InputDecoration(labelText: 'Subject'),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: type,
          items: const ['Quiz', 'Mid-Sem', 'End-Sem', 'Practical']
              .map((t) => DropdownMenuItem(value: t, child: Text(t)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => type = v);
          },
          decoration: const InputDecoration(labelText: 'Exam Type'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: dateCtrl,
                decoration: const InputDecoration(labelText: 'Date'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: timeCtrl,
                decoration: const InputDecoration(labelText: 'Time'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: roomCtrl,
          decoration: const InputDecoration(labelText: 'Venue / Hall'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: syllabusCtrl,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Syllabus Modules'),
        ),
      ],
    ),
    onSubmit: () async {
      if (titleCtrl.text.trim().isEmpty || subjectCtrl.text.trim().isEmpty) {
        return 'Enter exam title and subject.';
      }
      return service.createExam(
        title: titleCtrl.text,
        subject: subjectCtrl.text,
        type: type,
        dateStr: dateCtrl.text,
        timeStr: timeCtrl.text,
        room: roomCtrl.text,
        syllabus: syllabusCtrl.text,
      );
    },
  );
  titleCtrl.dispose();
  subjectCtrl.dispose();
  dateCtrl.dispose();
  timeCtrl.dispose();
  roomCtrl.dispose();
  syllabusCtrl.dispose();
}

Future<void> showCreateNoteDialog(
  BuildContext context,
  AcademicsService service,
) async {
  final titleCtrl = TextEditingController();
  final subjectCtrl = TextEditingController();
  final urlCtrl = TextEditingController();
  String category = 'Notes';
  String? uploadedFileName;
  String? uploadedFileSize;
  bool uploading = false;

  await _showFormDialog(
    context: context,
    title: 'Upload Study Note / PYQ',
    submitLabel: 'Save Material',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: category,
          decoration: const InputDecoration(labelText: 'Category'),
          items: const [
            DropdownMenuItem(value: 'Notes', child: Text('Notes')),
            DropdownMenuItem(value: 'Lectures', child: Text('Lectures')),
            DropdownMenuItem(value: 'Assignments', child: Text('Assignments')),
            DropdownMenuItem(value: 'Practicals', child: Text('Practicals')),
            DropdownMenuItem(value: 'Question Papers', child: Text('Question Papers')),
          ],
          onChanged: (v) {
            if (v != null) setState(() => category = v);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(labelText: 'Document Title'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: subjectCtrl,
          decoration: const InputDecoration(labelText: 'Subject'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: uploading
              ? null
              : () async {
                  final picked = await pickDeviceFile(
                    dialogTitle: 'Select Study Material (PDF, DOC, PPT, Image)',
                    extensions: const [
                      'pdf',
                      'doc',
                      'docx',
                      'ppt',
                      'pptx',
                      'png',
                      'jpg',
                      'jpeg',
                    ],
                  );
                  if (picked == null) return;
                  if (picked.sizeBytes > 12 * 1024 * 1024) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                            content: Text('File exceeds 12MB upload limit.')),
                      );
                    }
                    return;
                  }
                  setState(() => uploading = true);
                  final lower = picked.name.toLowerCase();
                  final mimeType = lower.endsWith('.pdf')
                      ? 'application/pdf'
                      : lower.endsWith('.png')
                          ? 'image/png'
                          : (lower.endsWith('.jpg') || lower.endsWith('.jpeg'))
                              ? 'image/jpeg'
                              : 'application/octet-stream';
                  final res = await service.uploadUniversityAsset(
                    kind: 'academic_pdf',
                    fileName: picked.name,
                    mimeType: mimeType,
                    base64Data: base64Encode(picked.bytes),
                  );
                  if (!ctx.mounted) return;
                  setState(() {
                    uploading = false;
                    if (res != null && res['fileUrl'] != null) {
                      urlCtrl.text = res['fileUrl'].toString();
                      uploadedFileName = picked.name;
                      final kb = (picked.sizeBytes / 1024).round();
                      uploadedFileSize = kb >= 1024
                          ? '${(picked.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
                          : '${kb < 1 ? 1 : kb} KB';
                      if (titleCtrl.text.trim().isEmpty) {
                        titleCtrl.text =
                            picked.name.replaceAll(RegExp(r'\.[^.]+$'), '');
                      }
                    }
                  });
                },
          icon: Icon(
            uploading ? Icons.hourglass_top_rounded : Icons.upload_file_rounded,
            size: 17,
          ),
          label: Text(
            uploading
                ? 'Uploading file to campus drive...'
                : uploadedFileName != null
                    ? 'Uploaded: $uploadedFileName ($uploadedFileSize)'
                    : 'Choose File from Device (PDF/PPT/Image)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: urlCtrl,
          decoration: const InputDecoration(
            labelText: 'Uploaded URL or External Link (https://...)',
            hintText: 'Auto-filled when you pick a file, or paste Drive URL',
          ),
        ),
      ],
    ),
    onSubmit: () async {
      if (uploading) return 'Please wait for file upload to finish.';
      if (titleCtrl.text.trim().isEmpty ||
          subjectCtrl.text.trim().isEmpty ||
          !urlCtrl.text.trim().toLowerCase().startsWith('http')) {
        return 'Enter title, subject, and upload a file or paste a valid https:// URL.';
      }
      return service.createNote(
        title: titleCtrl.text,
        subject: subjectCtrl.text,
        fileUrl: urlCtrl.text,
        category: category,
        fileSize: uploadedFileSize,
      );
    },
  );
  titleCtrl.dispose();
  subjectCtrl.dispose();
  urlCtrl.dispose();
}

Future<void> showCreateQuestionDialog(
  BuildContext context,
  AcademicsService service,
) async {
  final titleCtrl = TextEditingController();
  final subjectCtrl = TextEditingController();
  final descCtrl = TextEditingController();

  await _showFormDialog(
    context: context,
    title: 'Ask Academic Question',
    submitLabel: 'Post Question',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(labelText: 'Question Title'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: subjectCtrl,
          decoration: const InputDecoration(labelText: 'Subject'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: descCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Details / Concept doubt'),
        ),
      ],
    ),
    onSubmit: () async {
      if (titleCtrl.text.trim().isEmpty ||
          subjectCtrl.text.trim().isEmpty ||
          descCtrl.text.trim().isEmpty) {
        return 'Fill in title, subject, and description.';
      }
      return service.createQuestion(
        title: titleCtrl.text,
        subject: subjectCtrl.text,
        description: descCtrl.text,
      );
    },
  );
  titleCtrl.dispose();
  subjectCtrl.dispose();
  descCtrl.dispose();
}

Future<void> showCreateTaskDialog(
  BuildContext context,
  AcademicsService service,
) async {
  final titleCtrl = TextEditingController();
  final dueCtrl = TextEditingController(text: 'Today 8:00 PM');
  String category = 'Academic';
  String priority = 'NORMAL';

  await _showFormDialog(
    context: context,
    title: 'New Personal Task',
    submitLabel: 'Add Task',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(labelText: 'What needs to be done?'),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: category,
          items: const ['Academic', 'Exam Prep', 'Practical', 'Reminder']
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => category = v);
          },
          decoration: const InputDecoration(labelText: 'Category'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: priority,
                items: const ['HIGH', 'NORMAL', 'LOW']
                    .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => priority = v);
                },
                decoration: const InputDecoration(labelText: 'Priority'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: dueCtrl,
                decoration: const InputDecoration(labelText: 'Due'),
              ),
            ),
          ],
        ),
      ],
    ),
    onSubmit: () async {
      if (titleCtrl.text.trim().isEmpty) return 'Enter a task title.';
      return service.createTask(
        title: titleCtrl.text,
        category: category,
        priority: priority,
        dueDate: dueCtrl.text,
      );
    },
  );
  titleCtrl.dispose();
  dueCtrl.dispose();
}

Future<void> showCreateEventDialog(
  BuildContext context,
  AcademicsService service,
) async {
  final titleCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final dtCtrl = TextEditingController(text: 'Tomorrow · 5:00 PM');
  final venueCtrl = TextEditingController(text: 'Main Auditorium');
  String category = 'Club';

  await _showFormDialog(
    context: context,
    title: 'Publish Campus Event',
    submitLabel: 'Create Event',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(labelText: 'Event Title'),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: category,
          items: const ['Club', 'Workshop', 'Hackathon', 'Seminar', 'Cultural']
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => category = v);
          },
          decoration: const InputDecoration(labelText: 'Category'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: dtCtrl,
          decoration: const InputDecoration(labelText: 'Date & Time'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: venueCtrl,
          decoration: const InputDecoration(labelText: 'Venue'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: descCtrl,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Description'),
        ),
      ],
    ),
    onSubmit: () async {
      if (titleCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) {
        return 'Enter title and description.';
      }
      return service.createEvent(
        title: titleCtrl.text,
        description: descCtrl.text,
        dateTimeStr: dtCtrl.text,
        venue: venueCtrl.text,
        category: category,
      );
    },
  );
  titleCtrl.dispose();
  descCtrl.dispose();
  dtCtrl.dispose();
  venueCtrl.dispose();
}

Future<void> showCreateComplaintDialog(
  BuildContext context,
  AcademicsService service,
) async {
  final titleCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  String category = 'Hostel';

  await _showFormDialog(
    context: context,
    title: 'Raise Campus Support Ticket',
    submitLabel: 'Submit Ticket',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: category,
          items: const ['Hostel', 'Mess', 'Academics']
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => category = v);
          },
          decoration: const InputDecoration(labelText: 'Category'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(labelText: 'Subject / Issue'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: descCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Describe the issue'),
        ),
      ],
    ),
    onSubmit: () async {
      if (titleCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) {
        return 'Fill in issue title and details.';
      }
      return service.createComplaint(
        title: titleCtrl.text,
        description: descCtrl.text,
        category: category,
      );
    },
  );
  titleCtrl.dispose();
  descCtrl.dispose();
}

Future<void> showCreateLostFoundDialog(
  BuildContext context,
  AcademicsService service,
) async {
  final titleCtrl = TextEditingController();
  final locCtrl = TextEditingController();
  String status = 'Found';

  await _showFormDialog(
    context: context,
    title: 'Report Lost or Found Item',
    submitLabel: 'Post Item',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: status,
          items: const ['Found', 'Lost']
              .map((s) => DropdownMenuItem(value: s, child: Text(s)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => status = v);
          },
          decoration: const InputDecoration(labelText: 'Status'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(labelText: 'Item Description'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: locCtrl,
          decoration: const InputDecoration(labelText: 'Location Seen / Left'),
        ),
      ],
    ),
    onSubmit: () async {
      if (titleCtrl.text.trim().isEmpty || locCtrl.text.trim().isEmpty) {
        return 'Enter item description and location.';
      }
      return service.createLostFound(
        title: titleCtrl.text,
        location: locCtrl.text,
        status: status,
      );
    },
  );
  titleCtrl.dispose();
  locCtrl.dispose();
}

Future<void> showCreateFacultyDialog(
  BuildContext context,
  AcademicsService service,
) async {
  final nameCtrl = TextEditingController();
  final deptCtrl = TextEditingController(text: 'CSE');
  final cabinCtrl = TextEditingController();
  final hoursCtrl = TextEditingController(text: 'Mon–Fri · 3:00–5:00 PM');
  final emailCtrl = TextEditingController();

  await _showFormDialog(
    context: context,
    title: 'Add Faculty Member',
    submitLabel: 'Add Faculty',
    bodyBuilder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: 'Full Name (e.g. Dr. Nair)'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: deptCtrl,
          decoration: const InputDecoration(labelText: 'Department'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: cabinCtrl,
          decoration: const InputDecoration(labelText: 'Cabin / Office'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: hoursCtrl,
          decoration: const InputDecoration(labelText: 'Office Hours'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: emailCtrl,
          decoration: const InputDecoration(labelText: 'Email (optional)'),
        ),
      ],
    ),
    onSubmit: () async {
      if (nameCtrl.text.trim().isEmpty || deptCtrl.text.trim().isEmpty) {
        return 'Enter faculty name and department.';
      }
      return service.addFaculty(
        name: nameCtrl.text,
        department: deptCtrl.text,
        cabin: cabinCtrl.text,
        officeHours: hoursCtrl.text,
        email: emailCtrl.text,
      );
    },
  );
  nameCtrl.dispose();
  deptCtrl.dispose();
  cabinCtrl.dispose();
  hoursCtrl.dispose();
  emailCtrl.dispose();
}

Future<void> showUploadTimetablePdfDialog(
  BuildContext context,
  AcademicsService service,
) async {
  String branch = ['CSE', 'ECE', 'AIML', 'DSAI', 'MECH']
          .contains(service.selectedBranch.toUpperCase())
      ? service.selectedBranch.toUpperCase()
      : 'CSE';
  int semester = service.selectedSemester;
  String batch = service.selectedBatch;
  String? pickedName;
  String? pickedDataUrl;
  String pickedMime = 'application/pdf';

  String inferBranch(String name, String fallback) {
    final up = name.toUpperCase();
    if (up.contains('AIML') || up.contains('AI-ML')) return 'AIML';
    if (up.contains('DSAI')) return 'DSAI';
    if (up.contains('ECE')) return 'ECE';
    if (up.contains('MECH')) return 'MECH';
    if (up.contains('CSE')) return 'CSE';
    return fallback;
  }

  await _showFormDialog(
    context: context,
    title: 'Deploy Timetable (PDF / OCR)',
    submitLabel: 'Extract & Sync to DB',
    bodyBuilder: (ctx, setDialogState) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: branch,
          decoration: const InputDecoration(labelText: 'Target Branch'),
          items: const ['CSE', 'ECE', 'AIML', 'DSAI', 'MECH']
              .map((b) => DropdownMenuItem(value: b, child: Text(b)))
              .toList(),
          onChanged: (v) {
            if (v != null) setDialogState(() => branch = v);
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: semester,
                decoration: const InputDecoration(labelText: 'Semester'),
                items: List.generate(8, (i) => i + 1)
                    .map((s) => DropdownMenuItem(value: s, child: Text('Sem $s')))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => semester = v);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: ['All', 'Batch A', 'Batch B', 'Lab B1', 'Lab B2'].contains(batch)
                    ? batch
                    : 'All',
                decoration: const InputDecoration(labelText: 'Batch'),
                items: const ['All', 'Batch A', 'Batch B', 'Lab B1', 'Lab B2']
                    .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => batch = v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await pickDeviceFile(
              dialogTitle: 'Select Timetable PDF or Image',
              extensions: const ['pdf', 'png', 'jpg', 'jpeg'],
            );
            if (picked == null) return;
            if (picked.sizeBytes > 9 * 1024 * 1024) {
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('File too large (max 9 MB). Please choose a smaller PDF or image.'),
                  ),
                );
              }
              return;
            }
            final lower = picked.name.toLowerCase();
            final resolvedMime = lower.endsWith('.png')
                ? 'image/png'
                : (lower.endsWith('.jpg') || lower.endsWith('.jpeg'))
                    ? 'image/jpeg'
                    : 'application/pdf';
            final dataUrl =
                'data:$resolvedMime;base64,${base64Encode(picked.bytes)}';
            setDialogState(() {
              pickedName = picked.name;
              pickedDataUrl = dataUrl;
              pickedMime = resolvedMime;
              branch = inferBranch(picked.name, branch);
            });
          },
          icon: const Icon(Icons.upload_file_rounded, size: 18),
          label: Text(
            pickedName != null ? 'Selected: $pickedName ✓' : 'Pick Timetable PDF / Image *',
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Gemini Vision extracts classes, faculty & credits and syncs Web, Mobile & Desktop automatically.',
          style: TextStyle(fontSize: 11.5),
        ),
      ],
    ),
    onSubmit: () async {
      if (pickedDataUrl == null || pickedDataUrl!.isEmpty) {
        return 'Select a timetable PDF or image first.';
      }
      return service.importAndDeployTimetableDocument(
        fileBase64: pickedDataUrl!,
        mimeType: pickedMime,
        branch: branch,
        semester: semester,
        batch: batch,
      );
    },
  );
}
