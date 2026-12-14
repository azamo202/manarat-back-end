import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/providers.dart';
import '../../models/quiz.dart';
import 'review_card.dart';

class ResultScreen extends ConsumerWidget {
  const ResultScreen({super.key, required this.quizId, required this.resultId});

  final int quizId;
  final int resultId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (quizId: quizId, resultId: resultId);
    final detail = ref.watch(resultProvider(key));

    return AsyncView<ResultDetail>(
      value: detail,
      onRetry: () => ref.invalidate(resultProvider(key)),
      data: (detail) {
        final result = detail.result;
        return PageScroll(
          maxWidth: 860,
          onRefresh: () async {
            ref.invalidate(resultProvider(key));
            await ref.read(resultProvider(key).future).catchError((_) => detail);
          },
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => context.go('/quizzes/$quizId'),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('صفحة الاختبار'),
              ),
            ),
            const SizedBox(height: 8),
            _Summary(result: result),
            const SizedBox(height: 16),
            if (result.needsReview)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: NoticeBanner(
                  tone: Tone.warning,
                  message: 'بعض إجاباتك المقالية بانتظار تصحيح المعلّم، وقد ترتفع نتيجتك بعد اعتمادها.',
                ),
              ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (result.scoreVisible && result.passed != true)
                  FilledButton.icon(
                    onPressed: () => context.go('/quizzes/$quizId'),
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: const Text('إعادة المحاولة'),
                  ),
                OutlinedButton(onPressed: () => context.go('/learning'), child: const Text('العودة إلى تعلّمي')),
              ],
            ),
            const SizedBox(height: 32),
            if (detail.review.isNotEmpty) ...[
              const SectionTitle('مراجعة الإجابات'),
              for (var i = 0; i < detail.review.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: QuestionReviewCard(question: detail.review[i], index: i),
                ),
            ] else
              const NoticeBanner(
                tone: Tone.neutral,
                message: 'لا تُعرض الإجابات التفصيلية لهذا الاختبار.',
                icon: Icons.visibility_off_outlined,
              ),
          ],
        );
      },
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.result});

  final QuizResult result;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;

    if (!result.scoreVisible) {
      return Panel(
        child: Column(
          children: [
            Icon(Icons.mark_email_read_outlined, size: 44, color: colors.secondary),
            const SizedBox(height: 12),
            Text('تم تسليم إجاباتك', style: context.text.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              '${result.quizTitle ?? 'الاختبار'} · المحاولة ${result.attemptNumber}',
              style: context.text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text('تُعلن النتيجة لاحقاً بعد اعتمادها.', style: context.text.bodyMedium, textAlign: TextAlign.center),
          ],
        ),
      );
    }

    final passed = result.passed == true;
    final pending = result.needsReview;
    final percentage = result.percentage ?? 0;
    final tone = pending ? palette.warning : (passed ? palette.success : colors.error);
    final headline = pending
        ? 'نتيجة أولية'
        : (passed ? 'مبارك، اجتزت الاختبار' : 'لم تجتز الاختبار هذه المرة');
    final caption = pending
        ? 'تكتمل النتيجة بعد تصحيح الأسئلة المقالية.'
        : (passed ? 'نفعك الله بما تعلّمت وزادك علماً.' : 'راجع الدرس ثم حاول من جديد — العلم بالتكرار.');

    final ring = SizedBox(
      width: 132,
      height: 132,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: (percentage / 100).clamp(0.0, 1.0),
            strokeWidth: 10,
            strokeCap: StrokeCap.round,
            color: tone,
            backgroundColor: colors.surfaceContainerHigh,
          ),
          Center(
            child: Text(
              Fmt.percent(percentage),
              textDirection: TextDirection.ltr,
              style: context.text.headlineMedium?.copyWith(fontFamily: AppTheme.bodyFont, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${result.quizTitle ?? 'الاختبار'} · المحاولة ${result.attemptNumber}',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: 4),
        Text(headline, style: context.text.headlineMedium?.copyWith(color: tone)),
        const SizedBox(height: 4),
        Text(caption, style: context.text.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 20,
          runSpacing: 8,
          children: [
            MetaItem(Icons.grading_rounded, 'الدرجة: ${result.rawScore ?? 0} من ${result.maxScore ?? 0}'),
            if (result.passingScore != null) MetaItem(Icons.flag_outlined, 'النجاح من ${result.passingScore}%'),
            if (result.durationSeconds != null)
              MetaItem(Icons.schedule_rounded, 'المدة: ${Fmt.duration(result.durationSeconds!)}'),
            MetaItem(Icons.event_outlined, Fmt.dateTime(result.createdAt)),
          ],
        ),
      ],
    );

    return Panel(
      padding: const EdgeInsets.all(24),
      child: Breakpoints.isCompact(context)
          ? Column(children: [ring, const SizedBox(height: 20), copy])
          : Row(children: [ring, const SizedBox(width: 28), Expanded(child: copy)]),
    );
  }
}
