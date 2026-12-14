import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/states.dart';
import '../../models/quiz.dart';
import 'admin_providers.dart';
import 'questions_screen.dart';
import 'widgets/admin_widgets.dart';
import 'widgets/question_tile.dart';

/// Lets the author tick questions from the bank. Questions whose ids are in
/// [exclude] (already in the quiz) are shown as added. Returns the chosen
/// questions, or `null` when cancelled.
Future<List<Question>?> showQuestionPicker(BuildContext context, {required Set<int> exclude}) =>
    showAdminDialog<List<Question>>(
      context,
      maxWidth: 760,
      builder: (_) => _QuestionPicker(exclude: exclude),
    );

class _QuestionPicker extends ConsumerStatefulWidget {
  const _QuestionPicker({required this.exclude});

  final Set<int> exclude;

  @override
  ConsumerState<_QuestionPicker> createState() => _QuestionPickerState();
}

class _QuestionPickerState extends ConsumerState<_QuestionPicker> {
  QuestionsQuery _query = (page: 1, search: '', type: '');

  /// Kept in tick order, across pages and searches.
  final Map<int, Question> _chosen = {};

  void _toggle(Question question) {
    setState(() {
      if (_chosen.remove(question.id) == null) _chosen[question.id] = question;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final questions = ref.watch(adminQuestionsProvider(_query));

    return DialogFrame(
      title: 'إضافة من بنك الأسئلة',
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        FilledButton(
          onPressed: _chosen.isEmpty ? null : () => Navigator.of(context).pop(_chosen.values.toList()),
          child: Text(_chosen.isEmpty ? 'اختر أسئلة' : 'إضافة ${_chosen.length} إلى الاختبار'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilterBar(
            search: DebouncedSearchField(
              hint: 'ابحث في نص السؤال…',
              onChanged: (value) => setState(() => _query = (page: 1, search: value, type: _query.type)),
            ),
            filters: [
              AppDropdown<String>(
                value: _query.type,
                items: questionTypeFilters,
                onChanged: (value) => setState(() => _query = (page: 1, search: _query.search, type: value)),
              ),
            ],
          ),
          AsyncView<Paged<Question>>(
            value: questions,
            onRetry: () => ref.invalidate(adminQuestionsProvider(_query)),
            data: (page) {
              if (page.items.isEmpty) {
                return const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'لا توجد أسئلة',
                  message: 'غيّر البحث، أو أغلق هذه النافذة وأنشئ سؤالاً جديداً.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final question in page.items)
                    _PickRow(
                      question: question,
                      added: widget.exclude.contains(question.id),
                      chosen: _chosen.containsKey(question.id),
                      onTap: () => _toggle(question),
                    ),
                  PagerBar(
                    page: page.page,
                    lastPage: page.lastPage,
                    total: page.total,
                    onPage: (value) =>
                        setState(() => _query = (page: value, search: _query.search, type: _query.type)),
                  ),
                ],
              );
            },
          ),
          if (_chosen.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'المحدَّد: ${_chosen.length}',
                style: context.text.labelMedium?.copyWith(color: colors.secondary),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({required this.question, required this.added, required this.chosen, required this.onTap});

  final Question question;
  final bool added;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: chosen ? colors.primaryContainer.withValues(alpha: 0.45) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: chosen ? colors.primary : colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: added ? null : onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 10, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (added)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Icon(Icons.check_circle_rounded, size: 22, color: context.palette.success),
                  )
                else
                  Checkbox(value: chosen, onChanged: (_) => onTap()),
                const SizedBox(width: 4),
                Expanded(
                  child: Opacity(
                    opacity: added ? 0.6 : 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        QuestionSummary(question: question),
                        if (added)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'موجود في الاختبار',
                              style: context.text.labelSmall?.copyWith(color: context.palette.success),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
