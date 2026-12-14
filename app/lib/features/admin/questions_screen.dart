import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/admin_api.dart';
import '../../models/quiz.dart';
import 'admin_providers.dart';
import 'question_editor.dart';
import 'widgets/admin_widgets.dart';
import 'widgets/question_tile.dart';

/// Type filter choices: the empty string stands for "all types".
final questionTypeFilters = <(String, String)>[
  ('', 'كل الأنواع'),
  for (final type in QuestionType.values) (type.value, type.label),
];

class QuestionBankScreen extends ConsumerStatefulWidget {
  const QuestionBankScreen({super.key});

  @override
  ConsumerState<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends ConsumerState<QuestionBankScreen> {
  QuestionsQuery _query = (page: 1, search: '', type: '');
  int? _deleting;

  void _reload() {
    ref
      ..invalidate(adminQuestionsProvider)
      ..invalidate(adminQuizProvider);
  }

  Future<void> _edit([Question? question]) async {
    final saved = await showQuestionEditor(context, question: question);
    if (saved == null || !mounted) return;
    showMessage(context, question == null ? 'تمت إضافة السؤال.' : 'تم تحديث السؤال.');
    _reload();
  }

  Future<void> _delete(Question question) async {
    final used = question.quizzesCount;
    final sure = await confirm(
      context,
      title: 'حذف السؤال',
      message: used > 0
          ? 'هذا السؤال مستخدم في $used اختبار وسيُزال منها جميعاً. نتائج الطلاب السابقة تبقى كما هي. هل تريد الحذف؟'
          : 'سيُحذف السؤال من بنك الأسئلة. هل تريد المتابعة؟',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (!sure || !mounted) return;
    setState(() => _deleting = question.id);
    try {
      final message = await ref.read(adminApiProvider).deleteQuestion(question.id);
      if (!mounted) return;
      showMessage(context, message);
      _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _deleting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final questions = ref.watch(adminQuestionsProvider(_query));
    final filtered = _query.search.isNotEmpty || _query.type.isNotEmpty;

    return PageScroll(
      onRefresh: () async {
        ref.invalidate(adminQuestionsProvider);
        try {
          await ref.read(adminQuestionsProvider(_query).future);
        } catch (_) {
          // Shown by the error state.
        }
      },
      children: [
        PageHeader(
          title: 'بنك الأسئلة',
          subtitle: 'أسئلة تُكتب مرة واحدة وتُستخدم في أي اختبار.',
          actions: [
            FilledButton.icon(
              onPressed: _edit,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('سؤال جديد'),
            ),
          ],
        ),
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
              return filtered
                  ? const EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'لا توجد أسئلة مطابقة',
                      message: 'جرّب كلمة بحث أخرى أو غيّر نوع السؤال.',
                    )
                  : EmptyState(
                      icon: Icons.quiz_outlined,
                      title: 'بنك الأسئلة فارغ',
                      message: 'أضف أول سؤال لتستخدمه في اختباراتك.',
                      actionLabel: 'سؤال جديد',
                      onAction: _edit,
                    );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final question in page.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Panel(
                      padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 6, 14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: QuestionSummary(question: question, showUsage: true)),
                          IconButton(
                            tooltip: 'تعديل',
                            onPressed: () => _edit(question),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          if (_deleting == question.id)
                            const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.4),
                              ),
                            )
                          else
                            IconButton(
                              tooltip: 'حذف',
                              onPressed: () => _delete(question),
                              icon: Icon(Icons.delete_outline_rounded, color: context.colors.error),
                            ),
                        ],
                      ),
                    ),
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
      ],
    );
  }
}
