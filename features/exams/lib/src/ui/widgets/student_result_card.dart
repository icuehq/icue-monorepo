import 'package:exams/src/models/exam_results.dart';
import 'package:exams/src/ui/exam_helpers.dart';
import 'package:material_ui/material_ui.dart';

class StudentResultCard extends StatelessWidget {
  const StudentResultCard({
    super.key,
    required this.result,
    required this.isExpanded,
    required this.onToggleExpand,
  });

  final ExamResult result;
  final bool isExpanded;
  final VoidCallback onToggleExpand;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final isPassed = r.isPassed;
    final isResultNA =
        r.result?.toUpperCase() == 'N/A' ||
        r.result?.toUpperCase() == 'NA' ||
        r.status?.toUpperCase() == 'NA';
    final gradeColor = ExamHelpers.getGradeColor(r.grade);
    final resultColor = isResultNA
        ? const Color(0xFF64748B)
        : (isPassed ? const Color(0xFF10B981) : const Color(0xFFEF4444));

    final hasSubjects = r.subjectMarks != null && r.subjectMarks!.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header Row
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: hasSubjects ? onToggleExpand : null,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  // Rank Badge
                  ExamHelpers.buildRankBadge(r.rank),
                  const SizedBox(width: 10),

                  // Student Name, Roll No & Admission No
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.studentName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (r.rollNo != null && r.rollNo!.isNotEmpty) ...[
                              Text(
                                'Roll: ${r.rollNo}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              if (r.admissionNumber != null &&
                                  r.admissionNumber!.isNotEmpty) ...[
                                const Text(
                                  ' • ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF94A3B8),
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    'Adm: ${r.admissionNumber}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ],
                            ] else if (r.admissionNumber != null &&
                                r.admissionNumber!.isNotEmpty) ...[
                              Text(
                                'Adm: ${r.admissionNumber}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Total Marks & Percentage
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        r.displayPercentage,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: isPassed
                              ? const Color(0xFF0F172A)
                              : const Color(0xFFB91C1C),
                        ),
                      ),
                      if (r.totalMarks != null && r.maximumMarks != null)
                        Text(
                          '${r.totalMarks} / ${r.maximumMarks}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF64748B),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 8),

                  // Grade Badge
                  if (r.grade != null && r.grade!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: gradeColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: gradeColor.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        r.grade!,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: gradeColor,
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),

                  // Result Pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: resultColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: resultColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      r.result?.toUpperCase() ?? (isPassed ? 'PASS' : 'FAIL'),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: resultColor,
                      ),
                    ),
                  ),

                  if (hasSubjects) ...[
                    const SizedBox(width: 2),
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: const Color(0xFF94A3B8),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Expandable Subject Marks Breakdown
          if (isExpanded && hasSubjects) ...[
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAFC),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Subject-wise Breakdown',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...r.subjectMarks!.map((sub) {
                    final subPassed = sub.isPassed;
                    final isNotEntered =
                        sub.status?.toUpperCase() == 'NOT_ENTERED';
                    final isAbsent = sub.status?.toUpperCase() == 'ABSENT';
                    final isNA = sub.status?.toUpperCase() == 'NA';

                    String statusLabel;
                    Color statusColor;
                    Color statusBg;

                    if (isAbsent) {
                      statusLabel = 'ABSENT';
                      statusColor = const Color(0xFFEF4444);
                      statusBg = const Color(0xFFFEE2E2);
                    } else if (isNA) {
                      statusLabel = 'N/A';
                      statusColor = const Color(0xFF64748B);
                      statusBg = const Color(0xFFF1F5F9);
                    } else if (isNotEntered) {
                      statusLabel = 'PENDING';
                      statusColor = const Color(0xFFF59E0B);
                      statusBg = const Color(0xFFFEF3C7);
                    } else if (subPassed) {
                      statusLabel = 'PASS';
                      statusColor = const Color(0xFF10B981);
                      statusBg = const Color(0xFFDCFCE7);
                    } else {
                      statusLabel = 'FAIL';
                      statusColor = const Color(0xFFEF4444);
                      statusBg = const Color(0xFFFEE2E2);
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Text(
                              sub.subject,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              (isAbsent || isNotEntered || isNA) &&
                                      sub.marks == null
                                  ? '-'
                                  : '${sub.marks ?? '-'}/${sub.maximumMarks ?? '-'}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF334155),
                              ),
                            ),
                          ),
                          if (sub.passingMarks != null)
                            Expanded(
                              flex: 2,
                              child: Text(
                                'Pass: ${sub.passingMarks}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusBg,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
