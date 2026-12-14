import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/providers.dart';
import '../../data/student_api.dart';
import '../../models/quiz.dart';
import 'attempt_engine.dart';
import 'question_input.dart';
import 'question_media.dart';

/// Talks to the API on behalf of the [AttemptEngine].
class _ApiGateway implements AttemptGateway {
  const _ApiGateway(this._api, this._quizId, this._attemptId);

  final StudentApi _api;
  final int _quizId;
  final int _attemptId;

  @override
  Future<int?> save(List<AnswerPayload> answers) => _api.saveAnswers(_quizId, _attemptId, answers);

  @override
  Future<SubmitOutcome> submit(List<AnswerPayload> answers) => _api.submitAttempt(_quizId, _attemptId, answers);
}

/// The attempt in progress for a quiz. This screen never *starts* an
/// attempt (the quiz page does, after the student confirms): it resumes the
/// running one, so refreshing the page or reopening the app is always safe.
final _sessionProvider = FutureProvider.autoDispose.family<AttemptSession?, int>((ref, quizId) async {
  final api = ref.watch(studentApiProvider);
  final quiz = await api.quiz(quizId);
  final attemptId = quiz.my.activeAttemptId;
  if (attemptId == null) return null;
  return api.attempt(quizId, attemptId);
});

class AttemptScreen extends ConsumerWidget {
  const AttemptScreen({super.key, required this.quizId});

  final int quizId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(_sessionProvider(quizId));

    if (session.hasError && !session.isLoading) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'رجوع',
            icon: const Icon(Icons.arrow_forward_rounded),
            onPressed: () => context.go('/quizzes/$quizId'),
          ),
        ),
        body: ErrorState(error: session.error!, onRetry: () => ref.invalidate(_sessionProvider(quizId))),
      );
    }
    if (!session.hasValue || session.isLoading) {
      return const Scaffold(body: LoadingState(label: 'جارٍ تجهيز الاختبار…'));
    }

    final value = session.value;
    if (value == null || !value.attempt.isInProgress || value.questions.isEmpty) {
      final resultId = value?.attempt.resultId;
      return Scaffold(
        body: MessageState(
          icon: Icons.fact_check_outlined,
          title: resultId == null ? 'لا توجد محاولة جارية' : 'انتهت هذه المحاولة',
          message: resultId == null ? 'ابدأ الاختبار من صفحته.' : 'تم تسليم إجاباتك وتصحيحها.',
          actionLabel: resultId == null ? 'صفحة الاختبار' : 'عرض النتيجة',
          onAction: () =>
              context.go(resultId == null ? '/quizzes/$quizId' : '/quizzes/$quizId/results/$resultId'),
        ),
      );
    }

    return _AttemptView(key: ValueKey(value.attempt.id), quizId: quizId, session: value);
  }
}

class _AttemptView extends ConsumerStatefulWidget {
  const _AttemptView({super.key, required this.quizId, required this.session});

  final int quizId;
  final AttemptSession session;

  @override
  ConsumerState<_AttemptView> createState() => _AttemptViewState();
}

class _AttemptViewState extends ConsumerState<_AttemptView> with WidgetsBindingObserver {
  late final AttemptEngine _engine;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    // Assigned before it is started: starting notifies the listener, which
    // reads the field.
    _engine = AttemptEngine(
      session: widget.session,
      gateway: _ApiGateway(ref.read(studentApiProvider), widget.quizId, widget.session.attempt.id),
    );
    _engine
      ..addListener(_onEngineChanged)
      ..start();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _engine
      ..removeListener(_onEngineChanged)
      ..dispose();
    super.dispose();
  }

  /// Going to the background (or closing the tab) saves immediately.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _engine.flush();
  }

  void _onEngineChanged() {
    if (!mounted || _left) return;
    final phase = _engine.phase;
    if (phase != AttemptPhase.submitted && phase != AttemptPhase.closed) return;

    _left = true;
    final resultId = _engine.outcome?.resultId ?? _engine.closedResultId;
    final quizId = widget.quizId;
    refreshLearning(ref);
    ref.invalidate(quizProvider(quizId));
    // Leave on the next frame: listeners must not navigate while notifying.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (phase == AttemptPhase.closed) showMessage(context, 'أُغلقت هذه المحاولة وتم تصحيح ما حُفظ من إجاباتك.');
      context.go(resultId == null ? '/quizzes/$quizId' : '/quizzes/$quizId/results/$resultId');
    });
  }

  Future<void> _confirmSubmit() async {
    final missing = _engine.unansweredCount;
    final sure = await confirm(
      context,
      title: 'تسليم الاختبار',
      message: missing == 0
          ? 'أجبت عن جميع الأسئلة. بعد التسليم لا يمكن تعديل الإجابات.'
          : 'بقي ${Fmt.questions(missing)} بلا إجابة. بعد التسليم لا يمكن تعديل الإجابات.',
      confirmLabel: 'تسليم',
      cancelLabel: missing == 0 ? 'إلغاء' : 'مراجعة الأسئلة',
    );
    if (sure) await _engine.submit();
  }

  Future<void> _confirmLeave() async {
    final timed = _engine.isTimed;
    final sure = await confirm(
      context,
      title: 'الخروج من الاختبار',
      message: timed
          ? 'إجاباتك محفوظة، لكن الوقت يستمر في العدّ أثناء غيابك. يمكنك العودة لإكمال المحاولة ما دام الوقت باقياً.'
          : 'إجاباتك محفوظة ويمكنك العودة لإكمال المحاولة لاحقاً.',
      confirmLabel: 'خروج',
      cancelLabel: 'متابعة الاختبار',
    );
    if (!sure || !mounted) return;
    await _engine.flush();
    if (!mounted) return;
    _left = true;
    ref.invalidate(quizProvider(widget.quizId));
    context.go('/quizzes/${widget.quizId}');
  }

  void _openNavigator() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: ListenableBuilder(
            listenable: _engine,
            builder: (context, _) => _QuestionMap(
              engine: _engine,
              onPick: (index) {
                _engine.goTo(index);
                Navigator.of(sheet).pop();
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_left) _confirmLeave();
      },
      child: ListenableBuilder(
        listenable: _engine,
        builder: (context, _) {
          final engine = _engine;
          final wide = Breakpoints.isWide(context);
          final busy = engine.phase == AttemptPhase.submitting;
          final expired = engine.timeIsUp;

          return Scaffold(
            appBar: AppBar(
              automaticallyImplyLeading: false,
              leading: IconButton(
                tooltip: 'الخروج من الاختبار',
                icon: const Icon(Icons.close_rounded),
                onPressed: busy ? null : _confirmLeave,
              ),
              title: Text(engine.quiz.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: [
                Center(child: _SaveBadge(status: engine.saveStatus, iconOnly: !wide)),
                if (engine.isTimed)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 12, end: 16),
                    child: Center(child: _TimerChip(seconds: engine.remainingSeconds ?? 0)),
                  )
                else
                  const SizedBox(width: 16),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: LinearProgressIndicator(
                  value: engine.answeredCount / engine.questions.length,
                  minHeight: 4,
                ),
              ),
            ),
            body: SafeArea(
              child: Stack(
                children: [
                  Column(
                    children: [
                      if (engine.submitError != null)
                        Padding(
                          padding: EdgeInsets.fromLTRB(Breakpoints.gutter(context), 12, Breakpoints.gutter(context), 0),
                          child: NoticeBanner(
                            tone: Tone.danger,
                            message: engine.submitError!,
                            action: TextButton(onPressed: busy ? null : engine.submit, child: const Text('إعادة التسليم')),
                          ),
                        ),
                      Expanded(
                        child: wide
                            ? ContentBox(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: _QuestionPane(engine: engine)),
                                    const SizedBox(width: 28),
                                    SizedBox(
                                      width: 300,
                                      child: SingleChildScrollView(
                                        padding: const EdgeInsets.symmetric(vertical: 24),
                                        child: Panel(child: _QuestionMap(engine: engine, onPick: engine.goTo)),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : ContentBox(child: _QuestionPane(engine: engine)),
                      ),
                      _BottomBar(
                        engine: engine,
                        busy: busy,
                        showMapButton: !wide,
                        onOpenMap: _openNavigator,
                        onSubmit: _confirmSubmit,
                      ),
                    ],
                  ),
                  if (busy || expired)
                    Positioned.fill(
                      child: ColoredBox(
                        color: context.colors.scrim.withValues(alpha: 0.55),
                        child: Center(
                          child: Panel(
                            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3)),
                                const SizedBox(height: 16),
                                Text(
                                  expired ? 'انتهى الوقت' : 'جارٍ تسليم الاختبار…',
                                  style: context.text.titleMedium,
                                ),
                                if (expired) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    engine.submitError == null
                                        ? 'تُسلَّم إجاباتك تلقائياً الآن.'
                                        : 'تعذّر الاتصال. نعيد المحاولة تلقائياً…',
                                    style: context.text.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The current question with its answering control.
class _QuestionPane extends StatelessWidget {
  const _QuestionPane({required this.engine});

  final AttemptEngine engine;

  @override
  Widget build(BuildContext context) {
    final question = engine.current;
    final colors = context.colors;
    final flagged = engine.isFlagged(question.id);

    return SingleChildScrollView(
      // A new question starts scrolled to the top.
      key: ValueKey('pane-${question.id}'),
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'السؤال ${engine.index + 1} من ${engine.questions.length}',
                          style: context.text.labelLarge?.copyWith(color: colors.secondary),
                        ),
                        StatusPill(question.type.label),
                        StatusPill(Fmt.points(question.points), tone: Tone.info),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: flagged ? 'إزالة علامة المراجعة' : 'علّم للمراجعة لاحقاً',
                    isSelected: flagged,
                    icon: const Icon(Icons.bookmark_border_rounded),
                    selectedIcon: Icon(Icons.bookmark_rounded, color: context.palette.warning),
                    onPressed: () => engine.toggleFlag(question.id),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(question.content, style: context.text.titleLarge?.copyWith(height: 1.8)),
              QuestionMediaView(media: question.media),
              if (question.hint != null) _Hint(key: ValueKey('hint-${question.id}'), text: question.hint!),
              const SizedBox(height: 22),
              QuestionInput(
                key: ValueKey('input-${question.id}'),
                question: question,
                value: engine.answerOf(question.id),
                enabled: engine.canEdit,
                onChanged: (value) => engine.setAnswer(question.id, value),
              ),
              if (engine.isAnswered(question.id) && engine.canEdit)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => engine.setAnswer(question.id, null),
                    icon: const Icon(Icons.backspace_outlined, size: 16),
                    label: const Text('مسح الإجابة'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatefulWidget {
  const _Hint({super.key, required this.text});

  final String text;

  @override
  State<_Hint> createState() => _HintState();
}

class _HintState extends State<_Hint> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: _open
          ? NoticeBanner(message: widget.text, tone: Tone.neutral, icon: Icons.lightbulb_outline_rounded)
          : Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => setState(() => _open = true),
                icon: const Icon(Icons.lightbulb_outline_rounded, size: 18),
                label: const Text('إظهار تلميح'),
              ),
            ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.engine,
    required this.busy,
    required this.showMapButton,
    required this.onOpenMap,
    required this.onSubmit,
  });

  final AttemptEngine engine;
  final bool busy;
  final bool showMapButton;
  final VoidCallback onOpenMap;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final locked = busy || !engine.canEdit;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: ContentBox(
        child: Row(
          children: [
            OutlinedButton(
              onPressed: engine.isFirst || busy ? null : engine.previous,
              child: const Text('السابق'),
            ),
            const SizedBox(width: 8),
            if (showMapButton)
              Expanded(
                child: TextButton.icon(
                  onPressed: onOpenMap,
                  icon: const Icon(Icons.grid_view_rounded, size: 18),
                  label: Text(
                    '${engine.answeredCount} / ${engine.questions.length}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
            else
              const Spacer(),
            const SizedBox(width: 8),
            if (engine.isLast)
              FilledButton.icon(
                onPressed: locked ? null : onSubmit,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('تسليم'),
              )
            else
              FilledButton(onPressed: busy ? null : engine.next, child: const Text('التالي')),
          ],
        ),
      ),
    );
  }
}

/// Grid of question numbers: jump anywhere, see what is answered or flagged.
class _QuestionMap extends StatelessWidget {
  const _QuestionMap({required this.engine, required this.onPick});

  final AttemptEngine engine;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('خريطة الأسئلة', style: context.text.titleMedium)),
            Text('${engine.answeredCount} / ${engine.questions.length}', style: context.text.labelMedium),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < engine.questions.length; i++)
              () {
                final id = engine.questions[i].id;
                final current = i == engine.index;
                final answered = engine.isAnswered(id);
                final flagged = engine.isFlagged(id);
                return Semantics(
                  button: true,
                  label: 'السؤال ${i + 1}${answered ? '، مُجاب' : '، غير مُجاب'}${flagged ? '، معلَّم للمراجعة' : ''}',
                  child: InkWell(
                    onTap: () => onPick(i),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: answered ? colors.primary : colors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: current ? colors.secondary : (flagged ? palette.warning : colors.outlineVariant),
                          width: current || flagged ? 2.4 : 1,
                        ),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: context.text.labelLarge?.copyWith(
                          color: answered ? colors.onPrimary : colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                );
              }(),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _Legend(color: colors.primary, label: 'مُجاب'),
            _Legend(color: colors.surface, border: colors.outlineVariant, label: 'غير مُجاب'),
            _Legend(color: colors.surface, border: palette.warning, label: 'للمراجعة'),
          ],
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.border});

  final Color color;
  final Color? border;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: border == null ? null : Border.all(color: border!, width: 2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: context.text.bodySmall),
      ],
    );
  }
}

class _TimerChip extends StatelessWidget {
  const _TimerChip({required this.seconds});

  final int seconds;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    final (Color background, Color foreground) = switch (seconds) {
      <= 60 => (colors.errorContainer, colors.onErrorContainer),
      <= 300 => (palette.warningContainer, palette.onWarningContainer),
      _ => (colors.surfaceContainerHigh, colors.onSurface),
    };
    return Semantics(
      label: 'الوقت المتبقي ${Fmt.clock(seconds)}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer_outlined, size: 18, color: foreground),
            const SizedBox(width: 6),
            Text(
              Fmt.clock(seconds),
              textDirection: TextDirection.ltr,
              style: context.text.titleSmall?.copyWith(
                color: foreground,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaveBadge extends StatelessWidget {
  const _SaveBadge({required this.status, this.iconOnly = false});

  final SaveStatus status;

  /// Phones have no room for the label: show the icon with a tooltip.
  final bool iconOnly;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String label, Color? color) = switch (status) {
      SaveStatus.saved => (Icons.cloud_done_outlined, 'الإجابات محفوظة', context.palette.success),
      SaveStatus.pending || SaveStatus.saving => (Icons.cloud_upload_outlined, 'جارٍ الحفظ…', null),
      SaveStatus.failed => (Icons.cloud_off_outlined, 'تعذّر الحفظ — نعيد المحاولة', context.colors.error),
    };
    if (!iconOnly) return MetaItem(icon, label, color: color);
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        child: Icon(icon, size: 20, color: color ?? context.colors.onSurfaceVariant),
      ),
    );
  }
}
