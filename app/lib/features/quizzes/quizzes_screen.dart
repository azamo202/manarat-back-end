import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/providers.dart';
import '../../models/quiz.dart';
import 'result_tile.dart';

/// Tone + label for the student's standing on a quiz.
(String, Tone, IconData?) quizStanding(Quiz quiz) {
  final my = quiz.my;
  if (my.hasActiveAttempt) return ('محاولة جارية', Tone.warning, Icons.timelapse_rounded);
  if (my.passed) return ('ناجح', Tone.success, Icons.check_rounded);
  if (my.attempted) return ('لم يُجتز بعد', Tone.danger, null);
  if (!my.canStart) return ('مقفل', Tone.neutral, Icons.lock_outline_rounded);
  return ('جديد', Tone.info, null);
}

class QuizzesScreen extends ConsumerWidget {
  const QuizzesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quizzes = ref.watch(quizzesProvider);
    final results = ref.watch(myResultsProvider);

    return PageScroll(
      onRefresh: () async {
        ref
          ..invalidate(quizzesProvider)
          ..invalidate(myResultsProvider);
        await ref.read(quizzesProvider.future).catchError((_) => const <Quiz>[]);
      },
      children: [
        const PageHeader(title: 'الاختبارات', subtitle: 'اختبر فهمك وتابع نتائجك.'),
        AsyncView<List<Quiz>>(
          value: quizzes,
          onRetry: () => ref.invalidate(quizzesProvider),
          data: (quizzes) {
            if (quizzes.isEmpty) {
              return const EmptyState(
                icon: Icons.fact_check_outlined,
                title: 'لا توجد اختبارات متاحة الآن',
                message: 'ستظهر الاختبارات هنا عندما ينشرها المعلّم.',
              );
            }
            // Running attempts first, then what can be taken, then the rest.
            int rank(Quiz q) => q.my.hasActiveAttempt ? 0 : (q.my.canStart && !q.my.passed ? 1 : (q.my.passed ? 3 : 2));
            final sorted = [...quizzes]..sort((a, b) => rank(a).compareTo(rank(b)));
            return ResponsiveGrid(
              minItemWidth: 320,
              maxColumns: 2,
              children: [for (final quiz in sorted) _QuizCard(quiz: quiz)],
            );
          },
        ),
        if (results.value case Paged<QuizResult>(:final items) when items.isNotEmpty) ...[
          const SizedBox(height: 40),
          const SectionTitle('نتائجي'),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(),
                  ResultTile(result: items[i]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({required this.quiz});

  final Quiz quiz;

  @override
  Widget build(BuildContext context) {
    final (label, tone, icon) = quizStanding(quiz);
    final my = quiz.my;

    return Panel(
      onTap: () => context.go('/quizzes/${quiz.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (quiz.contextLabel != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          quiz.contextLabel!,
                          style: context.text.bodySmall?.copyWith(color: context.colors.secondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    Text(quiz.title, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              StatusPill(label, tone: tone, icon: icon),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              MetaItem(Icons.help_outline_rounded, Fmt.questions(quiz.questionsCount)),
              MetaItem(
                Icons.timer_outlined,
                quiz.timeLimitMinutes == null ? 'بلا وقت محدد' : Fmt.minutes(quiz.timeLimitMinutes!),
              ),
              MetaItem(Icons.flag_outlined, 'النجاح من ${quiz.passingScore}%'),
              if (my.attemptsLeft != null) MetaItem(Icons.replay_rounded, 'المتبقي: ${Fmt.attempts(my.attemptsLeft!)}'),
            ],
          ),
          if (my.bestPercentage != null) ...[
            const SizedBox(height: 12),
            Text('أفضل نتيجة: ${Fmt.percent(my.bestPercentage)}', style: context.text.labelMedium),
          ],
          if (my.blockReason != null) ...[
            const SizedBox(height: 12),
            Text(my.blockReason!, style: context.text.bodySmall),
          ],
        ],
      ),
    );
  }
}
