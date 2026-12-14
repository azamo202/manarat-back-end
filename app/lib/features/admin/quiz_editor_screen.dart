import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/admin_api.dart';
import '../../models/quiz.dart';
import 'admin_providers.dart';
import 'quiz_questions_panel.dart';
import 'quiz_settings_form.dart';
import 'quizzes_screen.dart';
import 'widgets/admin_widgets.dart';

/// Creates a quiz ([quizId] == 0) or edits an existing one: its questions
/// and its settings.
class QuizEditorScreen extends ConsumerStatefulWidget {
  const QuizEditorScreen({super.key, required this.quizId});

  final int quizId;

  @override
  ConsumerState<QuizEditorScreen> createState() => _QuizEditorScreenState();
}

enum _Tab { questions, settings }

class _QuizEditorScreenState extends ConsumerState<QuizEditorScreen> {
  _Tab _tab = _Tab.questions;
  bool _questionsDirty = false;
  bool _statusBusy = false;

  bool get _creating => widget.quizId == 0;

  Future<void> _setStatus(Quiz quiz, QuizStatus status) async {
    if (_statusBusy) return;
    if (_questionsDirty) {
      showMessage(context, 'احفظ أسئلة الاختبار (أو تراجع عن تغييراتها) قبل تغيير حالته.', error: true);
      setState(() => _tab = _Tab.questions);
      return;
    }
    if (status == QuizStatus.published) {
      final sure = await confirm(
        context,
        title: 'نشر الاختبار',
        message: 'سيصبح «${quiz.title}» متاحاً للطلاب فوراً (ضمن فترة الإتاحة إن حدّدتها). هل تريد النشر؟',
        confirmLabel: 'نشر',
      );
      if (!sure || !mounted) return;
    }
    setState(() => _statusBusy = true);
    try {
      final message = await ref.read(adminApiProvider).setQuizStatus(quiz.id, status);
      if (!mounted) return;
      showMessage(context, message);
      invalidateQuizData(ref, quizId: quiz.id);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _statusBusy = false);
    }
  }

  Future<void> _leave() async {
    if (_questionsDirty) {
      final sure = await confirm(
        context,
        title: 'تغييرات غير محفوظة',
        message: 'لم تُحفظ تغييراتك على أسئلة الاختبار. هل تريد المغادرة وتجاهلها؟',
        confirmLabel: 'مغادرة',
        cancelLabel: 'البقاء',
        destructive: true,
      );
      if (!sure || !mounted) return;
    }
    context.go('/admin/quizzes');
  }

  @override
  Widget build(BuildContext context) {
    if (_creating) {
      return PageScroll(
        topPadding: 12,
        maxWidth: 860,
        children: [
          BackLink(label: 'كل الاختبارات', onTap: () => context.go('/admin/quizzes')),
          const PageHeader(
            title: 'اختبار جديد',
            subtitle: 'يُنشأ الاختبار كمسودة، ثم تضيف أسئلته وتنشره.',
          ),
          Panel(
            child: QuizSettingsForm(
              onSaved: (quiz) {
                invalidateQuizData(ref);
                showMessage(context, 'تم إنشاء الاختبار كمسودة. أضف الأسئلة ثم انشره.');
                context.go('/admin/quizzes/${quiz.id}');
              },
            ),
          ),
        ],
      );
    }

    final quiz = ref.watch(adminQuizProvider(widget.quizId));
    return PageScroll(
      topPadding: 12,
      maxWidth: 980,
      onRefresh: () async {
        ref.invalidate(adminQuizProvider(widget.quizId));
        try {
          await ref.read(adminQuizProvider(widget.quizId).future);
        } catch (_) {
          // Shown by the error state.
        }
      },
      children: [
        BackLink(label: 'كل الاختبارات', onTap: _leave),
        AsyncView<Quiz>(
          value: quiz,
          onRetry: () => ref.invalidate(adminQuizProvider(widget.quizId)),
          data: _editor,
        ),
      ],
    );
  }

  Widget _editor(Quiz quiz) {
    final actions = quizStatusActions(quiz.status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: quiz.title,
          subtitle: [
            if (quiz.lessonTitle != null) 'درس: ${quiz.lessonTitle}' else if (quiz.courseTitle != null) 'مقرر: ${quiz.courseTitle}' else 'اختبار عام',
            quiz.questionsCount == 0 ? 'بلا أسئلة' : Fmt.questions(quiz.questionsCount),
            'مجموع الدرجات ${quiz.totalPoints}',
          ].join(' · '),
          actions: [
            OutlinedButton.icon(
              onPressed: () => context.go('/admin/quizzes/${quiz.id}/analytics'),
              icon: const Icon(Icons.insights_rounded, size: 18),
              label: const Text('الإحصاءات'),
            ),
            for (var i = 0; i < actions.length; i++)
              if (i == 0)
                FilledButton.icon(
                  onPressed: _statusBusy ? null : () => _setStatus(quiz, actions[i].$1),
                  icon: Icon(actions[i].$3, size: 18),
                  label: Text(actions[i].$2),
                )
              else
                OutlinedButton.icon(
                  onPressed: _statusBusy ? null : () => _setStatus(quiz, actions[i].$1),
                  icon: Icon(actions[i].$3, size: 18),
                  label: Text(actions[i].$2),
                ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusPill(quiz.status.label, tone: quizStatusTone(quiz.status)),
            if (quiz.status == QuizStatus.draft)
              const MetaItem(Icons.visibility_off_outlined, 'المسودة لا تظهر للطلاب')
            else if (quiz.status == QuizStatus.archived)
              const MetaItem(Icons.visibility_off_outlined, 'المؤرشف لا يظهر للطلاب'),
            if (quiz.attemptsCount > 0)
              MetaItem(Icons.people_outline_rounded, Fmt.attempts(quiz.attemptsCount)),
          ],
        ),
        if (_statusBusy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(minHeight: 3)),
        const SizedBox(height: 20),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SegmentedButton<_Tab>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: _Tab.questions,
                icon: const Icon(Icons.quiz_outlined, size: 18),
                label: Text(_questionsDirty ? 'الأسئلة •' : 'الأسئلة'),
              ),
              const ButtonSegment(
                value: _Tab.settings,
                icon: Icon(Icons.tune_rounded, size: 18),
                label: Text('الإعدادات'),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (selection) => setState(() => _tab = selection.first),
          ),
        ),
        const SizedBox(height: 20),
        // Both parts stay alive so switching tabs never loses typed work.
        Visibility(
          visible: _tab == _Tab.questions,
          maintainState: true,
          child: QuizQuestionsPanel(
            quiz: quiz,
            onDirtyChanged: (dirty) {
              if (mounted && dirty != _questionsDirty) setState(() => _questionsDirty = dirty);
            },
          ),
        ),
        Visibility(
          visible: _tab == _Tab.settings,
          maintainState: true,
          child: Panel(
            child: QuizSettingsForm(
              quiz: quiz,
              onSaved: (saved) {
                showMessage(context, 'تم حفظ إعدادات الاختبار.');
                invalidateQuizData(ref, quizId: saved.id);
              },
            ),
          ),
        ),
      ],
    );
  }
}
