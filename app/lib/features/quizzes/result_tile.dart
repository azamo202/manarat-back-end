import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../models/quiz.dart';

/// Tone + label describing the outcome of a result.
(String, Tone) resultStatus(QuizResult result) {
  if (!result.scoreVisible) return ('تم التسليم', Tone.info);
  if (result.needsReview) return ('بانتظار التصحيح', Tone.warning);
  return result.passed == true ? ('ناجح', Tone.success) : ('لم يُجتز', Tone.danger);
}

/// One row in a list of the student's quiz results.
class ResultTile extends StatelessWidget {
  const ResultTile({super.key, required this.result, this.showQuizTitle = true});

  final QuizResult result;
  final bool showQuizTitle;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = resultStatus(result);
    return InkWell(
      onTap: () => context.go('/quizzes/${result.quizId}/results/${result.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    showQuizTitle ? (result.quizTitle ?? 'اختبار') : 'المحاولة ${result.attemptNumber}',
                    style: context.text.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (showQuizTitle) 'المحاولة ${result.attemptNumber}',
                      Fmt.dateTime(result.createdAt),
                    ].join(' · '),
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (result.scoreVisible && result.percentage != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: Text(Fmt.percent(result.percentage), style: context.text.titleMedium),
              ),
            StatusPill(label, tone: tone),
            const SizedBox(width: 4),
            Icon(Icons.chevron_left_rounded, color: context.colors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
