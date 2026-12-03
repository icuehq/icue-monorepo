import 'package:exams/src/models/exam_marks.dart';
import 'package:exams/src/models/exam_schedule.dart';
import 'package:exams/src/ui/marks_entry_fields.dart';
import 'package:exams/src/ui/widgets/correction_score_value.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showMarksCorrectionDialog({
  required BuildContext context,
  required ExamStudent student,
  required MarksEntryFields fields,
  required ExamSchedule schedule,
  required Future<void> Function({
    required num? newMarks,
    required String newStatus,
    required String reason,
    required ExamStudent student,
  })
  submitMarksCorrection,
}) async {
  final marksCtrl = fields.marksControllers[student.studentId];
  final newMarks = (student.status == 'ABSENT' || student.status == 'NA')
      ? null
      : num.tryParse(marksCtrl?.text.trim() ?? '');
  final newStatus = student.status == 'PRESENT' ? '' : student.status;

  // Validate marks if present
  if (student.status != 'ABSENT' && student.status != 'NA') {
    if (newMarks != null && newMarks > schedule.maximumMarks) {
      IcueToast.error(
        context,
        '${student.name}\'s mark ($newMarks) exceeds Maximum Marks (${schedule.maximumMarks})',
      );
      fields.marksFocusNodes[student.studentId]?.requestFocus();
      return;
    }
  }

  if (!fields.hasMarksChanged(student)) {
    IcueToast.error(
      context,
      'No changes detected in marks or attendance for ${student.name}.',
    );
    return;
  }

  final reasonController = TextEditingController();
  final formKey = GlobalKey<FormState>();

  final origMarks = fields.originalMarks[student.studentId];
  final origStatus = fields.originalStatus[student.studentId] ?? 'PRESENT';

  final theme = Theme.of(context);
  final primaryColor = theme.primaryColor;

  // Calculate delta if marks changed
  String? deltaText;
  bool isDeltaPositive = true;
  if (origStatus != 'ABSENT' &&
      origStatus != 'NA' &&
      student.status != 'ABSENT' &&
      student.status != 'NA') {
    final cur = origMarks ?? 0;
    final req = newMarks ?? 0;
    final diff = req - cur;
    if (diff > 0) {
      deltaText = '+$diff';
      isDeltaPositive = true;
    } else if (diff < 0) {
      deltaText = '$diff';
      isDeltaPositive = false;
    }
  } else if (origStatus == 'ABSENT' && student.status != 'ABSENT') {
    deltaText = 'Present';
    isDeltaPositive = true;
  } else if (origStatus != 'ABSENT' && student.status == 'ABSENT') {
    deltaText = 'Absent';
    isDeltaPositive = false;
  } else if (origStatus == 'NA' && student.status != 'NA') {
    deltaText = 'Scored';
    isDeltaPositive = true;
  } else if (origStatus != 'NA' && student.status == 'NA') {
    deltaText = 'Exempt';
    isDeltaPositive = false;
  }

  final quickReasons = [
    'Absent by mistake',
    'Re-evaluation',
    'Calculation error',
    'Data entry typo',
  ];

  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      return Dialog(
        backgroundColor: Colors.white,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        clipBehavior: Clip.antiAlias,
        child: StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 10, 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: primaryColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.rate_review_outlined,
                          color: primaryColor,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Request Marks Correction',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Submitted for Principal approval',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        color: const Color(0xFF94A3B8),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        onPressed: () => Navigator.of(ctx).pop(false),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1, color: Color(0xFFF1F5F9)),

                // 2. Scrollable Content
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Student Info & Score Comparison Card
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              children: [
                                // Student Details Header
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundColor: primaryColor
                                            .withValues(alpha: 0.12),
                                        child: Text(
                                          student.name.isNotEmpty
                                              ? student.name
                                                    .substring(0, 1)
                                                    .toUpperCase()
                                              : 'S',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: primaryColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              student.name,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF0F172A),
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              children: [
                                                if (student
                                                        .rollNo
                                                        ?.isNotEmpty ==
                                                    true)
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 1.5,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFFE2E8F0,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            4,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      'Roll: ${student.rollNo}',
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Color(
                                                          0xFF475569,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                if (student
                                                            .rollNo
                                                            ?.isNotEmpty ==
                                                        true &&
                                                    student
                                                            .admissionNumber
                                                            ?.isNotEmpty ==
                                                        true)
                                                  const SizedBox(width: 6),
                                                if (student
                                                        .admissionNumber
                                                        ?.isNotEmpty ==
                                                    true)
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 1.5,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFFE2E8F0,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            4,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      'Adm: ${student.admissionNumber}',
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Color(
                                                          0xFF475569,
                                                        ),
                                                      ),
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

                                const Divider(
                                  height: 1,
                                  color: Color(0xFFE2E8F0),
                                ),

                                // Side-by-Side Comparison Blocks
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      // Current Block
                                      Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFCBD5E1),
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Row(
                                                children: [
                                                  Icon(
                                                    Icons.history_rounded,
                                                    size: 13,
                                                    color: Color(0xFF64748B),
                                                  ),
                                                  SizedBox(width: 4),
                                                  Text(
                                                    'CURRENT',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: 0.5,
                                                      color: Color(0xFF64748B),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              CorrectionScoreValue(
                                                status: origStatus,
                                                marks: origMarks,
                                                maxMarks: schedule.maximumMarks,
                                                isRequested: false,
                                                primaryColor: primaryColor,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                                      // Connector Arrow & Delta Badge
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(6),
                                              decoration: const BoxDecoration(
                                                color: Color(0xFFE2E8F0),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.arrow_forward_rounded,
                                                size: 14,
                                                color: Color(0xFF475569),
                                              ),
                                            ),
                                            if (deltaText != null) ...[
                                              const SizedBox(height: 4),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 5,
                                                      vertical: 1.5,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: isDeltaPositive
                                                      ? const Color(0xFFDCFCE7)
                                                      : const Color(0xFFFEE2E2),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  deltaText,
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                    color: isDeltaPositive
                                                        ? const Color(
                                                            0xFF15803D,
                                                          )
                                                        : const Color(
                                                            0xFFB91C1C,
                                                          ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),

                                      // Requested Block
                                      Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: primaryColor.withValues(
                                              alpha: 0.05,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: primaryColor.withValues(
                                                alpha: 0.4,
                                              ),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .check_circle_outline_rounded,
                                                    size: 13,
                                                    color: primaryColor,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    'REQUESTED',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      letterSpacing: 0.5,
                                                      color: primaryColor,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              CorrectionScoreValue(
                                                status: student.status,
                                                marks: newMarks,
                                                maxMarks: schedule.maximumMarks,
                                                isRequested: true,
                                                primaryColor: primaryColor,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Reason Section Header
                          const Row(
                            children: [
                              Text(
                                'Reason for Correction',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              Text(
                                ' *',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFEF4444),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Tap a preset reason or enter your own:',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Quick Preset Reason Chips
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: quickReasons.map((reasonOption) {
                              final isSelected =
                                  reasonController.text.trim() == reasonOption;
                              return InkWell(
                                onTap: () {
                                  setDialogState(() {
                                    if (isSelected) {
                                      reasonController.clear();
                                    } else {
                                      reasonController.text = reasonOption;
                                    }
                                  });
                                },
                                borderRadius: BorderRadius.circular(20),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? primaryColor.withValues(alpha: 0.12)
                                        : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isSelected
                                          ? primaryColor
                                          : const Color(0xFFCBD5E1),
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isSelected) ...[
                                        Icon(
                                          Icons.check,
                                          size: 12,
                                          color: primaryColor,
                                        ),
                                        const SizedBox(width: 4),
                                      ],
                                      Text(
                                        reasonOption,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: isSelected
                                              ? primaryColor
                                              : const Color(0xFF334155),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),

                          const SizedBox(height: 10),

                          // Reason TextFormField
                          TextFormField(
                            controller: reasonController,
                            maxLines: 3,
                            minLines: 2,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF0F172A),
                            ),
                            decoration: InputDecoration(
                              hintText: 'e.g., By mistake Absent select, Re-evaluation of question 4...',
                              hintStyle: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF94A3B8),
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.all(12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(
                                  color: primaryColor,
                                  width: 1.5,
                                ),
                              ),
                              suffixIcon: reasonController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 16),
                                      color: const Color(0xFF94A3B8),
                                      onPressed: () {
                                        setDialogState(() {
                                          reasonController.clear();
                                        });
                                      },
                                    )
                                  : null,
                            ),
                            onChanged: (_) => setDialogState(() {}),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Reason is required for Principal approval';
                              }
                              if (val.trim().length < 3) {
                                return 'Reason must be at least 3 characters';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 12),

                          // Notice Banner
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFFDE68A),
                              ),
                            ),
                            child: const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.lock_clock,
                                  size: 15,
                                  color: Color(0xFFB45309),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Requires Principal approval. Field will be locked until reviewed.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF92400E),
                                      fontWeight: FontWeight.w500,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const Divider(height: 1, color: Color(0xFFF1F5F9)),

                // 3. Action Buttons Row
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF475569),
                              side: const BorderSide(color: Color(0xFFCBD5E1)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.send_rounded, size: 16),
                            label: const Text(
                              'Submit for Approval',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () {
                              if (formKey.currentState?.validate() == true) {
                                Navigator.of(ctx).pop(true);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );

  if (confirmed == true) {
    await submitMarksCorrection(
      student: student,
      newMarks: newMarks,
      newStatus: newStatus,
      reason: reasonController.text.trim(),
    );
  }
}
