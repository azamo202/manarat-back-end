import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../models/admin.dart';
import 'admin_providers.dart';
import 'widgets/admin_widgets.dart';

class QuizAnalyticsScreen extends ConsumerWidget {
  const QuizAnalyticsScreen({super.key, required this.quizId});

  final int quizId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analytics = ref.watch(adminQuizAnalyticsProvider(quizId));

    return PageScroll(
      topPadding: 12,
      onRefresh: () async {
        ref.invalidate(adminQuizAnalyticsProvider(quizId));
        try {
          await ref.read(adminQuizAnalyticsProvider(quizId).future);
        } catch (_) {
          // Shown by the error state.
        }
      },
      children: [
        BackLink(label: 'العودة إلى الاختبار', onTap: () => context.go('/admin/quizzes/$quizId')),
        AsyncView<QuizAnalytics>(
          value: analytics,
          onRetry: () => ref.invalidate(adminQuizAnalyticsProvider(quizId)),
          data: (data) => _Body(quizId: quizId, data: data),
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.quizId, required this.data});

  final int quizId;
  final QuizAnalytics data;

  @override
  Widget build(BuildContext context) {
    final wide = Breakpoints.isWide(context);
    final hasResults = data.completedAttempts > 0;

    final distribution = _Distribution(data: data);
    final top = _StudentsPanel(
      title: 'الأعلى درجة',
      emptyText: 'لا ناجحين بعد.',
      students: data.topStudents,
      tone: Tone.success,
    );
    final struggling = _StudentsPanel(
      title: 'يحتاجون متابعة',
      emptyText: 'لا راسبين — ما شاء الله.',
      students: data.strugglingStudents,
      tone: Tone.danger,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'إحصاءات: ${data.title}',
          subtitle: 'درجة النجاح ${data.passingScore}%',
          actions: [
            OutlinedButton.icon(
              onPressed: () => context.go('/admin/results?quiz_id=$quizId'),
              icon: const Icon(Icons.grading_outlined, size: 18),
              label: const Text('كل النتائج'),
            ),
          ],
        ),
        if (data.pendingReviews > 0) ...[
          NoticeBanner(
            tone: Tone.warning,
            icon: Icons.grading_rounded,
            message: '${data.pendingReviews} نتيجة بانتظار التصحيح اليدوي؛ الأرقام أدناه قد تتغيّر بعد تصحيحها.',
            action: TextButton(
              onPressed: () => context.go('/admin/results?needs_review=1&quiz_id=$quizId'),
              child: const Text('تصحيح'),
            ),
          ),
          const SizedBox(height: 16),
        ],
        ResponsiveGrid(
          minItemWidth: 180,
          maxColumns: 4,
          spacing: 12,
          children: [
            StatTile(
              icon: Icons.people_outline_rounded,
              label: 'الطلاب المشاركون',
              value: '${data.uniqueStudents}',
              caption: '${data.totalAttempts} محاولة، ${data.inProgressAttempts} جارية',
              tone: Tone.info,
            ),
            StatTile(
              icon: Icons.assignment_turned_in_outlined,
              label: 'المحاولات المسلَّمة',
              value: '${data.completedAttempts}',
              caption: 'نجح ${data.passCount} · لم ينجح ${data.failCount}',
            ),
            StatTile(
              icon: Icons.verified_outlined,
              label: 'نسبة النجاح',
              value: hasResults ? Fmt.percent(data.passRate) : '—',
              tone: Tone.success,
            ),
            StatTile(
              icon: Icons.speed_rounded,
              label: 'متوسط الدرجات',
              value: hasResults ? Fmt.percent(data.avgScore) : '—',
              caption: hasResults
                  ? 'الأعلى ${Fmt.percent(data.highestScore)} · الأدنى ${Fmt.percent(data.lowestScore)}'
                  : null,
            ),
            StatTile(
              icon: Icons.timer_outlined,
              label: 'متوسط مدة الحل',
              value: hasResults && data.avgDurationSeconds > 0 ? Fmt.clock(data.avgDurationSeconds) : '—',
              caption: hasResults && data.avgDurationSeconds > 0 ? Fmt.duration(data.avgDurationSeconds) : null,
            ),
          ],
        ),
        const SizedBox(height: 24),
        if (!hasResults)
          const Panel(
            child: EmptyState(
              icon: Icons.insights_rounded,
              title: 'لا توجد نتائج بعد',
              message: 'تظهر الإحصاءات التفصيلية بعد أول تسليم للاختبار.',
            ),
          )
        else ...[
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: distribution),
                const SizedBox(width: 16),
                Expanded(child: top),
                const SizedBox(width: 16),
                Expanded(child: struggling),
              ],
            )
          else ...[
            distribution,
            const SizedBox(height: 16),
            top,
            const SizedBox(height: 16),
            struggling,
          ],
          const SizedBox(height: 24),
          const SectionTitle('أداء الأسئلة'),
          if (data.questions.isEmpty)
            const Panel(child: Text('لا أسئلة في هذا الاختبار.'))
          else
            for (var i = 0; i < data.questions.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _QuestionStatCard(number: i + 1, stat: data.questions[i]),
              ),
        ],
      ],
    );
  }
}

class _Distribution extends StatelessWidget {
  const _Distribution({required this.data});

  final QuizAnalytics data;

  @override
  Widget build(BuildContext context) {
    final peak = data.distribution.fold<int>(1, (max, bucket) => bucket.count > max ? bucket.count : max);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('توزيع الدرجات', style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text('عدد التسليمات في كل شريحة.', style: context.text.bodySmall),
          const SizedBox(height: 12),
          for (final bucket in data.distribution)
            LabeledBar(label: bucket.label, fraction: bucket.count / peak, trailing: '${bucket.count}'),
        ],
      ),
    );
  }
}

class _StudentsPanel extends StatelessWidget {
  const _StudentsPanel({required this.title, required this.emptyText, required this.students, required this.tone});

  final String title;
  final String emptyText;
  final List<StudentScore> students;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.text.titleMedium),
          const SizedBox(height: 8),
          if (students.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(emptyText, style: context.text.bodySmall),
            )
          else
            for (final student in students)
              InkWell(
                onTap: () => context.go('/admin/results/${student.resultId}'),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              student.fullName,
                              style: context.text.titleSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text('المحاولة ${student.attemptNumber}', style: context.text.bodySmall),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(Fmt.percent(student.percentage), tone: tone),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _QuestionStatCard extends StatelessWidget {
  const _QuestionStatCard({required this.number, required this.stat});

  final int number;
  final QuestionStat stat;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    final answered = stat.totalAnswers > 0;
    final rateColor = !answered
        ? colors.outline
        : (stat.correctRate >= 70 ? palette.success : (stat.correctRate >= 40 ? palette.warning : colors.error));

    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$number.', style: context.text.labelLarge?.copyWith(color: colors.secondary)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(stat.content, style: context.text.titleSmall, maxLines: 3, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 12),
              Text(
                answered ? Fmt.percent(stat.correctRate) : '—',
                style: context.text.titleMedium?.copyWith(color: rateColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: answered ? (stat.correctRate / 100).clamp(0, 1).toDouble() : 0,
              minHeight: 8,
              color: rateColor,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusPill(stat.typeLabel),
              MetaItem(Icons.check_rounded, 'صحيحة ${stat.correctCount}', color: palette.success),
              MetaItem(Icons.close_rounded, 'خاطئة ${stat.wrongCount}', color: colors.error),
              MetaItem(Icons.remove_rounded, 'بلا إجابة ${stat.skipCount}'),
              if (stat.avgTimeSeconds > 0) MetaItem(Icons.timer_outlined, 'متوسط ${Fmt.clock(stat.avgTimeSeconds)}'),
            ],
          ),
        ],
      ),
    );
  }
}
