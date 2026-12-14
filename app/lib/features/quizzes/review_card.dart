import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/feedback.dart';
import '../../models/quiz.dart';
import 'question_media.dart';

/// One question of a finished attempt: what was asked, what the student
/// answered, how it was graded and — when revealed — the correct answer.
///
/// Shared by the student's result page and the teacher's grading screen
/// ([footer] carries the grading controls there).
class QuestionReviewCard extends StatelessWidget {
  const QuestionReviewCard({super.key, required this.question, required this.index, this.footer});

  final Question question;

  /// Zero-based position in the quiz.
  final int index;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final review = question.review;
    final colors = context.colors;

    final (String label, Tone tone, IconData icon) = switch (review) {
      null => ('—', Tone.neutral, Icons.remove_rounded),
      QuestionReview(pending: true) => ('بانتظار التصحيح', Tone.warning, Icons.hourglass_top_rounded),
      QuestionReview(answered: false) => ('لم يُجب', Tone.neutral, Icons.remove_circle_outline_rounded),
      QuestionReview(isCorrect: true) => ('صحيحة', Tone.success, Icons.check_circle_rounded),
      QuestionReview(:final pointsEarned) when pointsEarned > 0 => ('صحيحة جزئياً', Tone.warning, Icons.adjust_rounded),
      _ => ('خاطئة', Tone.danger, Icons.cancel_rounded),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('السؤال ${index + 1}', style: context.text.labelLarge?.copyWith(color: colors.secondary)),
                StatusPill(question.type.label),
                if (review != null) StatusPill(label, tone: tone, icon: icon),
                if (review != null)
                  Text(
                    '${review.pointsEarned} من ${Fmt.points(question.points)}',
                    style: context.text.labelMedium?.copyWith(color: colors.onSurfaceVariant),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(question.content, style: context.text.titleMedium),
            QuestionMediaView(media: question.media),
            const SizedBox(height: 16),
            _AnswerBody(question: question),
            if (question.explanation != null) ...[
              const SizedBox(height: 16),
              _Note(icon: Icons.lightbulb_outline_rounded, title: 'الشرح', text: question.explanation!),
            ],
            if (review?.feedback != null) ...[
              const SizedBox(height: 12),
              _Note(icon: Icons.rate_review_outlined, title: 'ملاحظة المعلّم', text: review!.feedback!),
            ],
            if (footer != null) ...[const SizedBox(height: 16), const Divider(), const SizedBox(height: 16), footer!],
          ],
        ),
      ),
    );
  }
}

class _AnswerBody extends StatelessWidget {
  const _AnswerBody({required this.question});

  final Question question;

  @override
  Widget build(BuildContext context) {
    final review = question.review;
    final answer = review?.answerValue ?? const <String, dynamic>{};
    final key = review?.correct;
    final type = question.type;

    if (type.isChoice) {
      final chosen = type == QuestionType.multipleSelect
          ? asIntList(answer['selected_option_ids']).toSet()
          : {?asIntOrNull(answer['selected_option_id'])};
      final correct = key == null
          ? null
          : (type == QuestionType.multipleSelect
              ? asIntList(key['selected_option_ids']).toSet()
              : {?asIntOrNull(key['selected_option_id'])});
      return Column(
        children: [
          for (final option in question.options)
            _OptionRow(
              text: option.content,
              chosen: chosen.contains(option.id),
              correct: correct?.contains(option.id),
              multi: type == QuestionType.multipleSelect,
            ),
        ],
      );
    }

    if (type.isText) {
      final accepted = key == null ? const <String>[] : asList(key['accepted']).map(asString).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LabeledBox(label: 'الإجابة', text: asStringOrNull(answer['text']) ?? '— لم تُكتب إجابة —'),
          if (accepted.isNotEmpty) ...[
            const SizedBox(height: 10),
            _LabeledBox(
              label: 'الإجابات المقبولة',
              text: accepted.expand((a) => a.split('|')).map((a) => a.trim()).join(' · '),
              positive: true,
            ),
          ],
        ],
      );
    }

    if (type == QuestionType.fillInBlank) {
      final given = asList(answer['answers']).map(asString).toList();
      final expected = key == null ? const <String>[] : asList(key['answers']).map(asString).toList();
      final count = [question.blanksCount, given.length, expected.length].reduce((a, b) => a > b ? a : b);
      return Column(
        children: [
          for (var i = 0; i < count; i++)
            _PairRow(
              head: 'الفراغ ${i + 1}',
              given: i < given.length && given[i].trim().isNotEmpty ? given[i] : null,
              expected: i < expected.length ? expected[i].split('|').map((a) => a.trim()).join(' أو ') : null,
            ),
        ],
      );
    }

    if (type == QuestionType.ordering) {
      final given = asIntList(answer['order']);
      final expected = key == null ? const <int>[] : asIntList(key['order']);
      String name(int id) => question.option(id)?.content ?? '—';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (given.isEmpty)
            const _LabeledBox(label: 'الترتيب', text: '— لم يُرتَّب —')
          else
            for (var i = 0; i < given.length; i++)
              _OptionRow(
                text: '${i + 1}. ${name(given[i])}',
                chosen: true,
                correct: expected.isEmpty ? null : (i < expected.length && expected[i] == given[i]),
                plain: true,
              ),
          if (expected.isNotEmpty) ...[
            const SizedBox(height: 10),
            _LabeledBox(
              label: 'الترتيب الصحيح',
              text: [for (var i = 0; i < expected.length; i++) '${i + 1}. ${name(expected[i])}'].join('\n'),
              positive: true,
            ),
          ],
        ],
      );
    }

    // Matching.
    final given = {
      for (final pair in asList(answer['pairs']).map(asMap)) asInt(pair['left_id']): asString(pair['right_value']),
    };
    final expected = key == null
        ? const <int, String>{}
        : {
            for (final pair in asList(key['pairs']).map(asMap)) asInt(pair['left_id']): asString(pair['right_value']),
          };
    return Column(
      children: [
        for (final option in question.options)
          _PairRow(
            head: option.content,
            given: (given[option.id] ?? '').trim().isEmpty ? null : given[option.id],
            expected: expected[option.id],
            exactMatch: true,
          ),
      ],
    );
  }
}

/// One selectable option, marked with what the student chose and whether it
/// was right.
class _OptionRow extends StatelessWidget {
  const _OptionRow({required this.text, required this.chosen, this.correct, this.multi = false, this.plain = false});

  final String text;
  final bool chosen;

  /// `null` when the answer key is hidden.
  final bool? correct;
  final bool multi;

  /// Ordering rows: no selection glyph, only right/wrong colouring.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;

    Color border = colors.outlineVariant;
    Color? fill;
    IconData? mark;
    Color markColor = colors.onSurfaceVariant;

    if (correct == true) {
      border = palette.success;
      fill = palette.successContainer.withValues(alpha: 0.55);
      mark = Icons.check_rounded;
      markColor = palette.success;
    } else if (chosen && correct == false) {
      border = colors.error;
      fill = colors.errorContainer.withValues(alpha: 0.55);
      mark = Icons.close_rounded;
      markColor = colors.error;
    } else if (chosen) {
      border = colors.primary;
      fill = colors.primaryContainer.withValues(alpha: 0.45);
    }

    final glyph = plain
        ? null
        : Icon(
            multi
                ? (chosen ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded)
                : (chosen ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded),
            size: 20,
            color: chosen ? colors.primary : colors.outline,
          );

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          if (glyph != null) ...[glyph, const SizedBox(width: 10)],
          Expanded(child: Text(text, style: context.text.bodyMedium)),
          if (chosen && !plain)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: Text('اختيارك', style: context.text.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
            ),
          if (mark != null) ...[const SizedBox(width: 8), Icon(mark, size: 20, color: markColor)],
        ],
      ),
    );
  }
}

/// "Prompt → student's answer / expected answer" row (blanks and matching).
class _PairRow extends StatelessWidget {
  const _PairRow({required this.head, this.given, this.expected, this.exactMatch = false});

  final String head;
  final String? given;
  final String? expected;

  /// When the comparison is an exact one (matching), the row can be coloured.
  final bool exactMatch;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    final bool? right = exactMatch && expected != null ? (given != null && given!.trim() == expected!.trim()) : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(
          color: right == null ? colors.outlineVariant : (right ? palette.success : colors.error),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(head, style: context.text.labelLarge),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.subdirectory_arrow_left_rounded, size: 16, color: colors.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  given ?? '— بلا إجابة —',
                  style: context.text.bodyMedium?.copyWith(color: given == null ? colors.onSurfaceVariant : null),
                ),
              ),
              if (right != null)
                Icon(
                  right ? Icons.check_rounded : Icons.close_rounded,
                  size: 18,
                  color: right ? palette.success : colors.error,
                ),
            ],
          ),
          if (expected != null && right != true) ...[
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.check_rounded, size: 16, color: palette.success),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('الصحيح: $expected', style: context.text.bodyMedium?.copyWith(color: palette.success)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LabeledBox extends StatelessWidget {
  const _LabeledBox({required this.label, required this.text, this.positive = false});

  final String label;
  final String text;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: positive ? palette.successContainer.withValues(alpha: 0.5) : colors.surfaceContainerLow,
        border: Border.all(color: positive ? palette.success.withValues(alpha: 0.5) : colors.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: context.text.labelSmall?.copyWith(color: positive ? palette.onSuccessContainer : colors.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          SelectableText(text, style: context.text.bodyMedium),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: colors.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.labelMedium?.copyWith(color: colors.onSecondaryContainer)),
                const SizedBox(height: 2),
                Text(text, style: context.text.bodyMedium?.copyWith(color: colors.onSecondaryContainer)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
