import 'package:exams/src/models/exam_results.dart';
import 'package:exams/src/ui/widgets/result_kpi_card.dart';
import 'package:material_ui/material_ui.dart';

class ResultSummarySliver extends StatelessWidget {
  const ResultSummarySliver({
    super.key,
    required this.passPercentage,
    required this.passCount,
    required this.failCount,
    required this.classAverage,
    required this.totalStudents,
    required this.topScorer,
  });

  final String passPercentage;
  final int passCount;
  final int failCount;
  final String classAverage;
  final int totalStudents;
  final ExamResult? topScorer;

  @override
  Widget build(BuildContext context) {
    final topScorer = this.topScorer;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: [
            Row(
              children: [
                // Pass Rate KPI
                Expanded(
                  child: ResultKpiCard(
                    title: 'Pass Rate',
                    value: '$passPercentage%',
                    subtitle: '$passCount Pass • $failCount Fail',
                    icon: Icons.check_circle_outline,
                    iconColor: const Color(0xFF10B981),
                    bgColor: const Color(0xFFF0FDF4),
                  ),
                ),
                const SizedBox(width: 10),
                // Class Average KPI
                Expanded(
                  child: ResultKpiCard(
                    title: 'Class Average',
                    value: '$classAverage%',
                    subtitle: 'Across $totalStudents students',
                    icon: Icons.insights_outlined,
                    iconColor: const Color(0xFF3B82F6),
                    bgColor: const Color(0xFFEFF6FF),
                  ),
                ),
              ],
            ),
            if (topScorer != null && topScorer.percentage != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.emoji_events_rounded,
                      color: Color(0xFFD97706),
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'TOP SCORER (Rank #1)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                              color: Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            topScorer.studentName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF78350F),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: Text(
                        topScorer.displayPercentage,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
