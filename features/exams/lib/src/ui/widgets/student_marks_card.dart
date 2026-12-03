import 'package:exams/src/models/exam_marks.dart';
import 'package:exams/src/models/exam_schedule.dart';
import 'package:exams/src/providers/exam_provider.dart';
import 'package:exams/src/ui/marks_entry_fields.dart';
import 'package:exams/src/ui/widgets/attendance_status_pill.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class StudentMarksCard extends StatelessWidget {
  const StudentMarksCard({
    super.key,
    required this.student,
    required this.visibleList,
    required this.theme,
    required this.savingStudentIds,
    required this.fields,
    required this.schedule,
    required this.handleStudentSaveOrCorrection,
    required this.saveSingleStudent,
    required this.focusNextStudentMark,
  });

  final ExamStudent student;
  final List<ExamStudent> visibleList;
  final ThemeData theme;
  final Set<int> savingStudentIds;
  final MarksEntryFields fields;
  final ExamSchedule schedule;
  final Future<void> Function(ExamStudent) handleStudentSaveOrCorrection;
  final Future<void> Function(ExamStudent, {bool isAutoSave}) saveSingleStudent;
  final void Function(int, List<ExamStudent>) focusNextStudentMark;

  @override
  Widget build(BuildContext context) {
    final isAbsent = student.status == 'ABSENT';
    final isNA = student.status == 'NA';
    final isPresent = !isAbsent && !isNA;
    final isSavingRow = savingStudentIds.contains(student.studentId);
    final examProvider = context.read<ExamProvider>();

    final marksCtrl = fields.marksControllers[student.studentId];
    final remarksCtrl = fields.remarksControllers[student.studentId];
    final focusNode = fields.marksFocusNodes[student.studentId];
    final remarksFocusNode = fields.remarksFocusNodes[student.studentId];

    final enteredMark = num.tryParse(marksCtrl?.text.trim() ?? '');
    final isMarkExceeded =
        enteredMark != null && enteredMark > schedule.maximumMarks;
    final isPassed =
        enteredMark != null && enteredMark >= schedule.passingMarks;

    final isBlocked = fields.isBlocked(student);
    final hasExisting = fields.hasExistingMarks(student);
    final hasChanged = hasExisting && fields.hasMarksChanged(student);

    return Container(
      decoration: BoxDecoration(
        color: isBlocked ? const Color(0xFFF8FAFC) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isMarkExceeded
              ? const Color(0xFFEF4444)
              : isBlocked
              ? const Color(0xFFFCD34D)
              : hasChanged
              ? const Color(0xFFFDBA74)
              : const Color(0xFFE2E8F0),
          width: (isMarkExceeded || isBlocked || hasChanged) ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Roll, Student Name, Adm No, Saved Badge & Save Action
            Row(
              children: [
                // Roll Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Text(
                    student.rollNo?.isNotEmpty == true
                        ? '#${student.rollNo}'
                        : '-',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF334155),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Name & Adm No
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                      if (student.admissionNumber?.isNotEmpty == true)
                        Text(
                          'Adm: ${student.admissionNumber}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
                // Save Indicator Badge / Correction Status Badge
                if (isSavingRow)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(strokeWidth: 1.5),
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Saving...',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (isBlocked)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFCD34D)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_clock,
                          size: 12,
                          color: Color(0xFFB45309),
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Pending Approval',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (hasChanged)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDBA74)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.edit_note,
                          size: 12,
                          color: Color(0xFFC2410C),
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Needs Approval',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFC2410C),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (student.isSaved)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle,
                          size: 12,
                          color: Color(0xFF15803D),
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Saved',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (student.marks != null || isAbsent || isNA)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Unsaved',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Pending',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                // Action Icon Button (Save / Correction / Locked)
                if (isBlocked)
                  const IconButton(
                    tooltip: 'Correction pending approval (Locked)',
                    iconSize: 20,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(minWidth: 32, minHeight: 32),
                    icon: Icon(Icons.lock, color: Color(0xFF94A3B8), size: 18),
                    onPressed: null,
                  )
                else if (hasChanged)
                  IconButton(
                    tooltip: 'Submit Correction Request',
                    iconSize: 20,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: isSavingRow
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.send_rounded,
                            color: theme.primaryColor,
                            size: 18,
                          ),
                    onPressed: isSavingRow
                        ? null
                        : () => handleStudentSaveOrCorrection(student),
                  )
                else
                  IconButton(
                    tooltip: 'Save for this student',
                    iconSize: 20,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: isSavingRow
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.save_outlined,
                            color: Color(0xFF475569),
                          ),
                    onPressed: isSavingRow
                        ? null
                        : () => handleStudentSaveOrCorrection(student),
                  ),
              ],
            ),

            const SizedBox(height: 12),

            // Row 2: Status Toggle Pills (Present / Absent / N/A)
            Row(
              children: [
                AttendanceStatusPill(
                  label: 'Present',
                  isActive: isPresent,
                  isDisabled: isBlocked,
                  activeBgColor: const Color(0xFFDCFCE7),
                  activeTextColor: const Color(0xFF15803D),
                  activeBorderColor: const Color(0xFF86EFAC),
                  onTap: () {
                    if (isBlocked) return;
                    if (isAbsent || isNA) {
                      examProvider.updateStudentStatus(
                        student.studentId,
                        'PRESENT',
                      );
                      focusNode?.requestFocus();
                    }
                  },
                ),
                const SizedBox(width: 8),
                AttendanceStatusPill(
                  label: 'Absent',
                  isActive: isAbsent,
                  isDisabled: isBlocked,
                  activeBgColor: const Color(0xFFFEE2E2),
                  activeTextColor: const Color(0xFFB91C1C),
                  activeBorderColor: const Color(0xFFFCA5A5),
                  onTap: () {
                    if (isBlocked) return;
                    if (student.status != 'ABSENT') {
                      marksCtrl?.clear();
                      examProvider.updateStudentStatus(
                        student.studentId,
                        'ABSENT',
                      );
                      // Auto save when toggled to absent ONLY IF no existing marks
                      if (!hasExisting) {
                        saveSingleStudent(student, isAutoSave: true);
                      }
                    }
                  },
                ),
                const SizedBox(width: 8),
                AttendanceStatusPill(
                  label: 'N/A',
                  isActive: isNA,
                  isDisabled: isBlocked,
                  activeBgColor: const Color(0xFFF1F5F9),
                  activeTextColor: const Color(0xFF475569),
                  activeBorderColor: const Color(0xFFCBD5E1),
                  onTap: () {
                    if (isBlocked) return;
                    if (student.status != 'NA') {
                      marksCtrl?.clear();
                      examProvider.updateStudentStatus(student.studentId, 'NA');
                      // Auto save when toggled to NA ONLY IF no existing marks
                      if (!hasExisting) {
                        saveSingleStudent(student, isAutoSave: true);
                      }
                    }
                  },
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Row 3: Marks Entry Input or Absent Notice
            if (isPresent) ...[
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: isBlocked
                            ? const Color(0xFFF1F5F9)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: TextField(
                        controller: marksCtrl,
                        focusNode: focusNode,
                        enabled: !isBlocked,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.next,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*'),
                          ),
                        ],
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isBlocked
                              ? const Color(0xFF64748B)
                              : const Color(0xFF0F172A),
                        ),
                        decoration: InputDecoration(
                          hintText: '0 - ${schedule.maximumMarks}',
                          hintStyle: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF94A3B8),
                            fontWeight: FontWeight.w400,
                          ),
                          prefixIcon: isBlocked
                              ? const Icon(
                                  Icons.lock_outline,
                                  size: 16,
                                  color: Color(0xFF94A3B8),
                                )
                              : null,
                          suffixText: '/ ${schedule.maximumMarks}',
                          suffixStyle: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: isMarkExceeded
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFFCBD5E1),
                            ),
                          ),
                          disabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: isMarkExceeded
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFFCBD5E1),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: isMarkExceeded
                                  ? const Color(0xFFEF4444)
                                  : theme.primaryColor,
                              width: 1.5,
                            ),
                          ),
                        ),
                        onChanged: (val) {
                          final parsed = num.tryParse(val.trim());
                          examProvider.updateStudentMark(
                            student.studentId,
                            parsed,
                          );
                        },
                        onSubmitted: (_) {
                          if (hasChanged) {
                            handleStudentSaveOrCorrection(student);
                          } else {
                            focusNextStudentMark(
                              student.studentId,
                              visibleList,
                            );
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Pass/Fail Pill Indicator
                  if (enteredMark != null && !isMarkExceeded)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isPassed
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isPassed
                              ? const Color(0xFF86EFAC)
                              : const Color(0xFFFCA5A5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isPassed ? Icons.check : Icons.close,
                            size: 13,
                            color: isPassed
                                ? const Color(0xFF15803D)
                                : const Color(0xFFB91C1C),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            isPassed ? 'Pass' : 'Fail',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isPassed
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFB91C1C),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (isMarkExceeded)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text(
                    'Exceeds maximum marks (${schedule.maximumMarks})',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFEF4444),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ] else ...[
              // Soft banner when Absent or NA
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isAbsent
                      ? const Color(0xFFFEF2F2)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isAbsent
                        ? const Color(0xFFFEE2E2)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isAbsent
                          ? Icons.person_off_outlined
                          : Icons.remove_circle_outline,
                      size: 16,
                      color: isAbsent
                          ? const Color(0xFFB91C1C)
                          : const Color(0xFF64748B),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isAbsent
                          ? 'Marked as Absent (Marks exempted)'
                          : 'Marked as Not Applicable (Exempted)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: isAbsent
                            ? const Color(0xFFB91C1C)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 8),

            // Row 4: Remarks Field (Compact)
            Container(
              height: 38,
              decoration: BoxDecoration(
                color: isBlocked
                    ? const Color(0xFFF1F5F9)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: remarksCtrl,
                focusNode: remarksFocusNode,
                enabled: !isBlocked,
                style: TextStyle(
                  fontSize: 12,
                  color: isBlocked
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF334155),
                ),
                decoration: InputDecoration(
                  hintText: 'Remarks / note (optional)',
                  hintStyle: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF94A3B8),
                  ),
                  prefixIcon: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 14,
                    color: Color(0xFF94A3B8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: theme.primaryColor,
                      width: 1.2,
                    ),
                  ),
                ),
                onChanged: (val) {
                  examProvider.updateStudentRemarks(student.studentId, val);
                },
              ),
            ),

            // Notice Banners
            if (isBlocked) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.lock_clock, size: 15, color: Color(0xFFB45309)),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Marks correction pending Principal approval. Fields are locked.',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (hasChanged) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: () => handleStudentSaveOrCorrection(student),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: theme.primaryColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: theme.primaryColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 15,
                        color: theme.primaryColor,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Existing marks modified. Tap to submit correction for approval.',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: theme.primaryColorDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: theme.primaryColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Submit',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
