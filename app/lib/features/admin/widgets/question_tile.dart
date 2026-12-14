import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../models/quiz.dart';
import '../question_editor.dart';

/// Pills describing a question: type, difficulty, points and how it is graded.
class QuestionBadges extends StatelessWidget {
  const QuestionBadges({super.key, required this.question, this.showUsage = false});

  final Question question;
  final bool showUsage;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusPill(question.type.label, tone: Tone.info),
        StatusPill(difficultyLabels[question.difficulty] ?? 'متوسط'),
        MetaItem(Icons.star_outline_rounded, Fmt.points(question.points)),
        if (question.media.isNotEmpty) MetaItem(Icons.attach_file_rounded, '${question.media.length}'),
        if (needsManualGrading(question))
          const StatusPill('تصحيح يدوي', tone: Tone.warning, icon: Icons.rate_review_outlined),
        if (showUsage)
          MetaItem(
            Icons.fact_check_outlined,
            question.quizzesCount == 0 ? 'غير مستخدم' : 'في ${question.quizzesCount} اختبار',
          ),
      ],
    );
  }
}

/// One-line summary of a question's answer key, for list rows.
String answerSummary(Question question) {
  final options = question.options;
  switch (question.type) {
    case QuestionType.longText:
      return 'إجابة مقالية تُصحَّح يدوياً';
    case QuestionType.shortText:
      return options.isEmpty
          ? 'إجابة قصيرة تُصحَّح يدوياً'
          : 'المقبول: ${options.map((o) => o.content).join(' · ')}';
    case QuestionType.ordering:
      return 'الترتيب: ${options.map((o) => o.content).join(' ← ')}';
    case QuestionType.matching:
      return options.map((o) => '${o.content} = ${o.matchTarget ?? ''}').join(' · ');
    case QuestionType.fillInBlank:
      return 'الفراغات: ${options.map((o) => o.content).join(' · ')}';
    default:
      final correct = options.where((o) => o.isCorrect).map((o) => o.content).join(' · ');
      return correct.isEmpty ? 'لا توجد إجابة صحيحة محدّدة' : 'الصحيح: $correct';
  }
}

/// Question text + badges + answer summary, shared by the bank and pickers.
class QuestionSummary extends StatelessWidget {
  const QuestionSummary({super.key, required this.question, this.showUsage = false});

  final Question question;
  final bool showUsage;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(question.content, style: context.text.titleSmall, maxLines: 3, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 8),
        QuestionBadges(question: question, showUsage: showUsage),
        const SizedBox(height: 6),
        Text(
          answerSummary(question),
          style: context.text.bodySmall,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
