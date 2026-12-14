import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/providers.dart';
import '../../data/student_api.dart';
import '../../models/course.dart';
import '../auth/auth_controller.dart';
import 'lesson_video.dart';

/// Share of a lesson that must be watched before it counts as completed.
/// Mirrors the server's `completion_threshold`; the server has the final say.
const _completionShare = 0.9;

class LessonScreen extends ConsumerWidget {
  const LessonScreen({super.key, required this.courseId, required this.lessonId});

  final int courseId;
  final int lessonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(courseProvider(courseId));
    final progress = ref.watch(lessonProgressProvider(lessonId));
    final learning = ref.watch(learningStateProvider);
    final isAdmin = ref.watch(authProvider.select((auth) => auth.isAdmin));

    void retry() {
      ref
        ..invalidate(courseProvider(courseId))
        ..invalidate(lessonProgressProvider(lessonId))
        ..invalidate(learningStateProvider);
    }

    final Widget body;
    final error = course.error ?? progress.error ?? learning.error;
    if (course.hasValue && progress.hasValue && learning.hasValue) {
      final ordered = course.value!.orderedLessons;
      final lesson = ordered.where((l) => l.id == lessonId).firstOrNull;
      if (lesson == null) {
        body = MessageState(
          icon: Icons.video_library_outlined,
          title: 'الدرس غير موجود',
          message: 'ربما حُذف هذا الدرس أو نُقل إلى مقرر آخر.',
          actionLabel: 'العودة إلى المقرر',
          onAction: () => context.go('/courses/$courseId'),
        );
      } else if (!isAdmin && !learning.value!.isUnlocked(ordered, lesson)) {
        body = MessageState(
          icon: Icons.lock_outline_rounded,
          title: 'هذا الدرس مقفل',
          message: 'أكمل الدروس السابقة واجتز اختباراتها ليُفتح لك هذا الدرس.',
          actionLabel: 'العودة إلى المقرر',
          onAction: () => context.go('/courses/$courseId'),
        );
      } else {
        body = _LessonBody(
          // A new lesson gets a fresh state (player, notes, counters).
          key: ValueKey(lesson.id),
          course: course.value!,
          lesson: lesson,
          initial: progress.value!,
          learning: learning.value!,
          isAdmin: isAdmin,
        );
      }
    } else if (error != null) {
      body = ErrorState(error: error, onRetry: retry);
    } else {
      body = const LoadingState();
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'العودة إلى المقرر',
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: () => context.go('/courses/$courseId'),
        ),
        title: Text(course.value?.title ?? 'الدرس', maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(child: body),
    );
  }
}

class _LessonBody extends ConsumerStatefulWidget {
  const _LessonBody({
    super.key,
    required this.course,
    required this.lesson,
    required this.initial,
    required this.learning,
    required this.isAdmin,
  });

  final Course course;
  final Lesson lesson;
  final LessonProgress initial;
  final LearningState learning;
  final bool isAdmin;

  @override
  ConsumerState<_LessonBody> createState() => _LessonBodyState();
}

class _LessonBodyState extends ConsumerState<_LessonBody> {
  late final StudentApi _api;
  late final TextEditingController _notes;

  late double _watched;
  late int _synced;
  late bool _completed;
  bool _syncing = false;
  bool _marking = false;

  Timer? _syncTimer;
  Timer? _notesTimer;
  late String _savedNotes;
  _NotesStatus _notesStatus = _NotesStatus.idle;

  int get _duration => widget.lesson.durationSeconds <= 0 ? 1 : widget.lesson.durationSeconds;

  @override
  void initState() {
    super.initState();
    // Everything dispose() needs is captured eagerly: `ref` is gone by then.
    _api = ref.read(studentApiProvider);
    _savedNotes = widget.initial.notes ?? '';
    _notes = TextEditingController(text: _savedNotes);
    _watched = widget.initial.currentSecond.toDouble();
    _synced = widget.initial.currentSecond;
    _completed = widget.initial.isCompleted;
    _syncTimer = Timer.periodic(const Duration(seconds: 10), (_) => _sync());
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _notesTimer?.cancel();
    // Last-chance save. The widget is going away, so results are ignored.
    final seconds = _watched.floor();
    if (seconds > _synced) {
      unawaited(_api.syncProgress(widget.lesson.id, seconds: seconds).then((_) {}, onError: (_) {}));
    }
    if (_notes.text != _savedNotes) {
      unawaited(_api.saveNotes(widget.lesson.id, _notes.text).then((_) {}, onError: (_) {}));
    }
    _notes.dispose();
    super.dispose();
  }

  void _onWatched(double seconds) {
    if (!mounted) return;
    final before = _watched;
    setState(() => _watched = (_watched + seconds).clamp(0, _duration.toDouble()));
    // Save straight away at the moment the lesson becomes complete.
    final threshold = _completionShare * _duration;
    if (!_completed && before < threshold && _watched >= threshold) _sync();
  }

  Future<void> _sync({bool markCompleted = false}) async {
    final seconds = _watched.floor();
    if (_syncing || (!markCompleted && seconds <= _synced)) return;
    _syncing = true;
    try {
      final progress = await _api.syncProgress(widget.lesson.id, seconds: seconds, completed: markCompleted);
      _synced = seconds;
      if (!mounted) return;
      if (progress.isCompleted && !_completed) {
        setState(() => _completed = true);
        refreshLearning(ref);
        ref.invalidate(lessonQuizzesProvider(widget.lesson.id));
        showMessage(context, 'أحسنت! أتممت مشاهدة الدرس.');
      }
    } on ApiException catch (error) {
      // Background saves fail silently (the next tick retries); only an
      // explicit action reports the failure.
      if (markCompleted && mounted) showError(context, error);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _markCompleted() async {
    setState(() => _marking = true);
    await _sync(markCompleted: true);
    if (mounted) setState(() => _marking = false);
  }

  void _onNotesChanged(String _) {
    _notesTimer?.cancel();
    setState(() => _notesStatus = _NotesStatus.pending);
    _notesTimer = Timer(const Duration(milliseconds: 1200), _saveNotes);
  }

  Future<void> _saveNotes() async {
    final text = _notes.text;
    if (text == _savedNotes) {
      if (mounted) setState(() => _notesStatus = _NotesStatus.idle);
      return;
    }
    setState(() => _notesStatus = _NotesStatus.saving);
    try {
      await _api.saveNotes(widget.lesson.id, text);
      _savedNotes = text;
      if (!mounted) return;
      // Typing may have continued while the request was in flight.
      setState(() => _notesStatus = _notes.text == text ? _NotesStatus.saved : _NotesStatus.pending);
    } on ApiException {
      if (mounted) setState(() => _notesStatus = _NotesStatus.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lesson = widget.lesson;
    final ordered = widget.course.orderedLessons;
    final index = ordered.indexWhere((l) => l.id == lesson.id);
    final next = index >= 0 && index + 1 < ordered.length ? ordered[index + 1] : null;
    final previous = index > 0 ? ordered[index - 1] : null;

    // Fresh learning state (it is refreshed after completion / quiz results).
    final learning = ref.watch(learningStateProvider).value ?? widget.learning;
    final quizzesPassed = lesson.quizzes.every((q) => learning.passedQuizIds.contains(q.id));
    final canAdvance = widget.isAdmin || (_completed && quizzesPassed);
    final share = (_watched / _duration).clamp(0.0, 1.0);
    final wide = Breakpoints.isWide(context);

    final resumeAt = widget.initial.isCompleted || widget.initial.currentSecond >= _duration - 10
        ? 0
        : widget.initial.currentSecond;

    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LessonVideo(videoId: lesson.youtubeVideoId, startAt: resumeAt, onWatched: _onWatched),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('الدرس ${index + 1} من ${ordered.length}', style: context.text.labelLarge?.copyWith(color: context.colors.secondary)),
            if (_completed)
              const StatusPill('مكتمل', tone: Tone.success, icon: Icons.check_rounded)
            else
              StatusPill('${(share * 100).round()}% تمت مشاهدته'),
          ],
        ),
        const SizedBox(height: 8),
        Text(lesson.title, style: context.text.headlineMedium),
        const SizedBox(height: 6),
        MetaItem(Icons.schedule_rounded, Fmt.duration(lesson.durationSeconds)),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(value: _completed ? 1 : share, minHeight: 6),
        ),
        if (!_completed && !canEmbedVideo) ...[
          const SizedBox(height: 16),
          NoticeBanner(
            message: 'بعد مشاهدة الدرس كاملاً في المتصفح، أكّد إتمامه هنا لفتح الاختبار والدرس التالي.',
            action: FilledButton.tonal(
              onPressed: _marking ? null : _markCompleted,
              child: Text(_marking ? 'جارٍ الحفظ…' : 'أتممت المشاهدة'),
            ),
          ),
        ],
        const SizedBox(height: 24),
        for (final quiz in lesson.quizzes) ...[
          _QuizCallout(
            quizId: quiz.id,
            title: quiz.title,
            passed: learning.passedQuizIds.contains(quiz.id),
            attempted: learning.attemptedQuizIds.contains(quiz.id),
            unlocked: _completed || widget.isAdmin,
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        Row(
          children: [
            if (previous != null)
              OutlinedButton.icon(
                onPressed: () => context.go('/courses/${widget.course.id}/lessons/${previous.id}'),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('السابق'),
              ),
            const Spacer(),
            if (next != null)
              Tooltip(
                message: canAdvance ? '' : 'أكمل هذا الدرس واجتز اختباره أولاً',
                child: FilledButton.icon(
                  onPressed: canAdvance ? () => context.go('/courses/${widget.course.id}/lessons/${next.id}') : null,
                  icon: Icon(canAdvance ? Icons.arrow_back_rounded : Icons.lock_outline_rounded, size: 18),
                  iconAlignment: IconAlignment.end,
                  label: const Text('الدرس التالي'),
                ),
              )
            else if (canAdvance)
              FilledButton.tonalIcon(
                onPressed: () => context.go('/courses/${widget.course.id}'),
                icon: const Icon(Icons.emoji_events_outlined, size: 18),
                label: const Text('أتممت المقرر'),
              ),
          ],
        ),
      ],
    );

    final notes = Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.edit_note_rounded, color: context.colors.secondary),
              const SizedBox(width: 8),
              Expanded(child: Text('ملاحظاتي', style: context.text.titleMedium)),
              _NotesBadge(status: _notesStatus, onRetry: _saveNotes),
            ],
          ),
          const SizedBox(height: 4),
          Text('خاصة بك، وتُحفظ تلقائياً أثناء الكتابة.', style: context.text.bodySmall),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            onChanged: _onNotesChanged,
            minLines: wide ? 12 : 6,
            maxLines: wide ? 22 : 14,
            maxLength: 10000,
            decoration: const InputDecoration(hintText: 'دوّن فوائد الدرس هنا…', counterText: ''),
          ),
        ],
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 16, bottom: 48),
      child: ContentBox(
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 13, child: main),
                  const SizedBox(width: 28),
                  Expanded(flex: 7, child: notes),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [main, const SizedBox(height: 24), notes],
              ),
      ),
    );
  }
}

enum _NotesStatus { idle, pending, saving, saved, failed }

class _NotesBadge extends StatelessWidget {
  const _NotesBadge({required this.status, required this.onRetry});

  final _NotesStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      _NotesStatus.idle => const SizedBox.shrink(),
      _NotesStatus.pending || _NotesStatus.saving => Text('جارٍ الحفظ…', style: context.text.bodySmall),
      _NotesStatus.saved => MetaItem(Icons.check_rounded, 'تم الحفظ', color: context.palette.success),
      _NotesStatus.failed => TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('تعذّر الحفظ — أعد المحاولة'),
          style: TextButton.styleFrom(foregroundColor: context.colors.error),
        ),
    };
  }
}

/// Invitation to take the quiz attached to this lesson.
class _QuizCallout extends StatelessWidget {
  const _QuizCallout({
    required this.quizId,
    required this.title,
    required this.passed,
    required this.attempted,
    required this.unlocked,
  });

  final int quizId;
  final String title;
  final bool passed;
  final bool attempted;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;

    final String caption;
    if (passed) {
      caption = 'اجتزت هذا الاختبار.';
    } else if (!unlocked) {
      caption = 'يُفتح بعد إتمام مشاهدة الدرس.';
    } else if (attempted) {
      caption = 'لم تجتزه بعد — حاول مرة أخرى لفتح الدرس التالي.';
    } else {
      caption = 'اجتزه لفتح الدرس التالي.';
    }

    return Panel(
      color: passed ? palette.successContainer.withValues(alpha: 0.45) : colors.secondaryContainer.withValues(alpha: 0.4),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            passed ? Icons.verified_rounded : Icons.fact_check_outlined,
            color: passed ? palette.success : colors.secondary,
            size: 28,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(caption, style: context.text.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (passed)
            TextButton(onPressed: () => context.go('/quizzes/$quizId'), child: const Text('عرض'))
          else
            FilledButton(
              onPressed: unlocked ? () => context.go('/quizzes/$quizId') : null,
              child: Text(attempted ? 'إعادة الاختبار' : 'إلى الاختبار'),
            ),
        ],
      ),
    );
  }
}
