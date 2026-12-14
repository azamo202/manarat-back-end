import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/admin_api.dart';
import '../../data/providers.dart';
import '../../models/quiz.dart';
import 'admin_providers.dart';
import 'widgets/admin_widgets.dart';

Tone quizStatusTone(QuizStatus status) => switch (status) {
      QuizStatus.published => Tone.success,
      QuizStatus.draft => Tone.warning,
      QuizStatus.archived => Tone.neutral,
    };

/// Status changes the server allows from [status], with their button labels.
List<(QuizStatus, String, IconData)> quizStatusActions(QuizStatus status) => switch (status) {
      QuizStatus.draft => const [(QuizStatus.published, 'نشر الاختبار', Icons.publish_rounded)],
      QuizStatus.published => const [
          (QuizStatus.draft, 'إعادة إلى المسودات', Icons.edit_note_rounded),
          (QuizStatus.archived, 'أرشفة', Icons.archive_outlined),
        ],
      QuizStatus.archived => const [
          (QuizStatus.published, 'إعادة النشر', Icons.publish_rounded),
          (QuizStatus.draft, 'إعادة إلى المسودات', Icons.edit_note_rounded),
        ],
    };

/// Refreshes everything that shows quizzes after one of them changed.
void invalidateQuizData(WidgetRef ref, {int? quizId}) {
  ref
    ..invalidate(adminQuizzesProvider)
    ..invalidate(adminStatsProvider)
    ..invalidate(adminCourseProvider)
    ..invalidate(quizzesProvider);
  if (quizId != null) {
    ref
      ..invalidate(adminQuizProvider(quizId))
      ..invalidate(quizProvider(quizId));
  }
}

class AdminQuizzesScreen extends ConsumerStatefulWidget {
  const AdminQuizzesScreen({super.key});

  @override
  ConsumerState<AdminQuizzesScreen> createState() => _AdminQuizzesScreenState();
}

class _AdminQuizzesScreenState extends ConsumerState<AdminQuizzesScreen> {
  QuizzesQuery _query = (page: 1, search: '', status: '');
  int? _busyId;

  Future<void> _act(Quiz quiz, Future<String> Function(AdminApi api) action) async {
    if (_busyId != null) return;
    setState(() => _busyId = quiz.id);
    try {
      final message = await action(ref.read(adminApiProvider));
      if (!mounted) return;
      showMessage(context, message);
      invalidateQuizData(ref, quizId: quiz.id);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _duplicate(Quiz quiz) async {
    if (_busyId != null) return;
    setState(() => _busyId = quiz.id);
    try {
      final copy = await ref.read(adminApiProvider).duplicateQuiz(quiz.id);
      if (!mounted) return;
      invalidateQuizData(ref);
      showMessage(context, 'تم إنشاء نسخة من الاختبار كمسودة.');
      context.go('/admin/quizzes/${copy.id}');
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _delete(Quiz quiz) async {
    final sure = await confirm(
      context,
      title: 'حذف الاختبار',
      message: quiz.attemptsCount > 0
          ? 'للاختبار «${quiz.title}» ${quiz.attemptsCount} محاولة مسجّلة. بحذفه يختفي من عند الطلاب، والأفضل أرشفته إن أردت الاحتفاظ بنتائجه ظاهرة. هل تريد الحذف؟'
          : 'سيُحذف الاختبار «${quiz.title}». أسئلته تبقى في بنك الأسئلة. هل تريد المتابعة؟',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (sure) await _act(quiz, (api) => api.deleteQuiz(quiz.id));
  }

  @override
  Widget build(BuildContext context) {
    final quizzes = ref.watch(adminQuizzesProvider(_query));
    final filtered = _query.search.isNotEmpty || _query.status.isNotEmpty;

    return PageScroll(
      onRefresh: () async {
        ref.invalidate(adminQuizzesProvider);
        try {
          await ref.read(adminQuizzesProvider(_query).future);
        } catch (_) {
          // Shown by the error state.
        }
      },
      children: [
        PageHeader(
          title: 'الاختبارات',
          subtitle: 'أنشئ الاختبارات، أضف أسئلتها ثم انشرها للطلاب.',
          actions: [
            FilledButton.icon(
              onPressed: () => context.go('/admin/quizzes/new'),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('اختبار جديد'),
            ),
          ],
        ),
        FilterBar(
          search: DebouncedSearchField(
            hint: 'ابحث بعنوان الاختبار…',
            onChanged: (value) => setState(() => _query = (page: 1, search: value, status: _query.status)),
          ),
          filters: [
            AppDropdown<String>(
              value: _query.status,
              items: [
                ('', 'كل الحالات'),
                for (final status in QuizStatus.values) (status.value, status.label),
              ],
              onChanged: (value) => setState(() => _query = (page: 1, search: _query.search, status: value)),
            ),
          ],
        ),
        AsyncView<Paged<Quiz>>(
          value: quizzes,
          onRetry: () => ref.invalidate(adminQuizzesProvider(_query)),
          data: (page) {
            if (page.items.isEmpty) {
              return filtered
                  ? const EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'لا توجد اختبارات مطابقة',
                      message: 'جرّب كلمة بحث أخرى أو غيّر الحالة.',
                    )
                  : EmptyState(
                      icon: Icons.fact_check_outlined,
                      title: 'لا توجد اختبارات بعد',
                      message: 'أنشئ اختباراً، أضف إليه الأسئلة ثم انشره.',
                      actionLabel: 'اختبار جديد',
                      onAction: () => context.go('/admin/quizzes/new'),
                    );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final quiz in page.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _QuizRow(
                      quiz: quiz,
                      busy: _busyId == quiz.id,
                      onStatus: (status) => _act(quiz, (api) => api.setQuizStatus(quiz.id, status)),
                      onDuplicate: () => _duplicate(quiz),
                      onDelete: () => _delete(quiz),
                    ),
                  ),
                PagerBar(
                  page: page.page,
                  lastPage: page.lastPage,
                  total: page.total,
                  onPage: (value) =>
                      setState(() => _query = (page: value, search: _query.search, status: _query.status)),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _QuizRow extends StatelessWidget {
  const _QuizRow({
    required this.quiz,
    required this.busy,
    required this.onStatus,
    required this.onDuplicate,
    required this.onDelete,
  });

  final Quiz quiz;
  final bool busy;
  final ValueChanged<QuizStatus> onStatus;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final actions = quizStatusActions(quiz.status);

    return Card(
      child: InkWell(
        onTap: () => context.go('/admin/quizzes/${quiz.id}'),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 6, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(quiz.title, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                    if (quiz.contextLabel != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        quiz.lessonTitle != null ? 'درس: ${quiz.lessonTitle}' : 'مقرر: ${quiz.courseTitle}',
                        style: context.text.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusPill(quiz.status.label, tone: quizStatusTone(quiz.status)),
                        MetaItem(
                          Icons.help_outline_rounded,
                          quiz.questionsCount == 0 ? 'بلا أسئلة' : Fmt.questions(quiz.questionsCount),
                          color: quiz.questionsCount == 0 ? colors.error : null,
                        ),
                        MetaItem(
                          Icons.timer_outlined,
                          quiz.timeLimitMinutes == null ? 'بلا وقت محدد' : '${quiz.timeLimitMinutes} دقيقة',
                        ),
                        MetaItem(Icons.flag_outlined, 'النجاح من ${quiz.passingScore}%'),
                        MetaItem(
                          Icons.people_outline_rounded,
                          quiz.attemptsCount == 0 ? 'لا محاولات' : Fmt.attempts(quiz.attemptsCount),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)),
                )
              else
                PopupMenuButton<String>(
                  tooltip: 'إجراءات',
                  onSelected: (value) {
                    switch (value) {
                      case 'edit':
                        context.go('/admin/quizzes/${quiz.id}');
                      case 'analytics':
                        context.go('/admin/quizzes/${quiz.id}/analytics');
                      case 'results':
                        context.go('/admin/results?quiz_id=${quiz.id}');
                      case 'duplicate':
                        onDuplicate();
                      case 'delete':
                        onDelete();
                      default:
                        onStatus(QuizStatus.parse(value));
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'edit', child: _MenuRow(Icons.edit_outlined, 'تعديل الاختبار وأسئلته')),
                    const PopupMenuItem(value: 'analytics', child: _MenuRow(Icons.insights_rounded, 'الإحصاءات')),
                    const PopupMenuItem(value: 'results', child: _MenuRow(Icons.grading_outlined, 'نتائج الطلاب')),
                    const PopupMenuDivider(),
                    for (final (status, label, icon) in actions)
                      PopupMenuItem(value: status.value, child: _MenuRow(icon, label)),
                    const PopupMenuItem(value: 'duplicate', child: _MenuRow(Icons.copy_rounded, 'إنشاء نسخة')),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'delete',
                      child: _MenuRow(Icons.delete_outline_rounded, 'حذف', color: colors.error),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label, {this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color ?? context.colors.onSurfaceVariant),
        const SizedBox(width: 12),
        Flexible(child: Text(label, style: TextStyle(color: color), overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
