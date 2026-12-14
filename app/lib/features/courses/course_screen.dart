import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/providers.dart';
import '../../models/course.dart';
import '../auth/auth_controller.dart';
import '../quizzes/question_media.dart';

class CourseScreen extends ConsumerWidget {
  const CourseScreen({super.key, required this.courseId});

  final int courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(courseProvider(courseId));
    final state = ref.watch(learningStateProvider).value ?? LearningState.empty;
    final auth = ref.watch(authProvider);

    return AsyncView<Course>(
      value: course,
      onRetry: () => ref.invalidate(courseProvider(courseId)),
      data: (course) => PageScroll(
        onRefresh: () async {
          ref
            ..invalidate(courseProvider(courseId))
            ..invalidate(learningStateProvider);
          await ref.read(courseProvider(courseId).future).catchError((_) => course);
        },
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => context.go('/courses'),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('كل المقررات'),
            ),
          ),
          const SizedBox(height: 8),
          _Header(course: course, state: state, signedIn: auth.isSignedIn, isAdmin: auth.isAdmin),
          const SizedBox(height: 32),
          _Curriculum(course: course, state: state, signedIn: auth.isSignedIn, isAdmin: auth.isAdmin),
        ],
      ),
    );
  }
}

/// Opens a lesson, or explains why it cannot be opened yet.
void _openLesson(
  BuildContext context, {
  required Course course,
  required Lesson lesson,
  required bool signedIn,
  required bool unlocked,
}) {
  final path = '/courses/${course.id}/lessons/${lesson.id}';
  if (!signedIn) {
    context.go(Uri(path: '/login', queryParameters: {'from': path}).toString());
  } else if (!unlocked) {
    showMessage(context, 'أكمل الدروس السابقة واجتز اختباراتها لفتح هذا الدرس.');
  } else {
    context.go(path);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.course, required this.state, required this.signedIn, required this.isAdmin});

  final Course course;
  final LearningState state;
  final bool signedIn;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final wide = Breakpoints.isWide(context);
    final ordered = course.orderedLessons;
    final done = ordered.where(state.isLessonDone).length;
    final next = state.nextUp(ordered);
    final started = done > 0 || ordered.any((l) => state.completedLessonIds.contains(l.id));

    final cover = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: CourseCover(title: course.title, imageUrl: course.coverUrl, seed: course.id),
    );

    final String cta;
    if (!signedIn) {
      cta = 'سجّل الدخول للبدء';
    } else if (next == null && ordered.isNotEmpty) {
      cta = 'مراجعة المقرر';
    } else {
      cta = started ? 'متابعة التعلّم' : 'ابدأ المقرر';
    }
    final target = next ?? ordered.firstOrNull;

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (course.level != null) ...[StatusPill(course.level!, tone: Tone.info), const SizedBox(height: 12)],
        Text(course.title, style: context.text.headlineLarge),
        if (course.teacher != null) ...[
          const SizedBox(height: 6),
          MetaItem(Icons.person_outline_rounded, course.teacher!),
        ],
        if (course.description != null) ...[
          const SizedBox(height: 14),
          Text(course.description!, style: context.text.bodyLarge),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 20,
          runSpacing: 8,
          children: [
            MetaItem(Icons.play_circle_outline_rounded, Fmt.lessons(course.lessonsCount)),
            if (course.totalDurationSeconds > 0)
              MetaItem(Icons.schedule_rounded, Fmt.duration(course.totalDurationSeconds)),
          ],
        ),
        if (signedIn && ordered.isNotEmpty) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(value: done / ordered.length, minHeight: 8),
                ),
              ),
              const SizedBox(width: 12),
              Text('$done من ${ordered.length}', style: context.text.labelMedium),
            ],
          ),
        ],
        const SizedBox(height: 22),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            if (target != null)
              FilledButton.icon(
                onPressed: () => _openLesson(
                  context,
                  course: course,
                  lesson: target,
                  signedIn: signedIn,
                  unlocked: true,
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(cta),
              ),
            if (course.planUrl != null)
              OutlinedButton.icon(
                onPressed: () async {
                  final opened = await openExternal(course.planUrl!);
                  if (!opened && context.mounted) showMessage(context, 'تعذّر فتح الملف.', error: true);
                },
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                label: const Text('الخطة الدراسية'),
              ),
          ],
        ),
      ],
    );

    if (!wide) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [cover, const SizedBox(height: 20), info]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 6, child: info),
        const SizedBox(width: 40),
        Expanded(flex: 5, child: cover),
      ],
    );
  }
}

class _Curriculum extends StatelessWidget {
  const _Curriculum({required this.course, required this.state, required this.signedIn, required this.isAdmin});

  final Course course;
  final LearningState state;
  final bool signedIn;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final ordered = course.orderedLessons;
    if (ordered.isEmpty) {
      return const EmptyState(
        icon: Icons.video_library_outlined,
        title: 'لم تُضف الدروس بعد',
        message: 'ستظهر دروس هذا المقرر هنا قريباً.',
      );
    }

    final number = {for (var i = 0; i < ordered.length; i++) ordered[i].id: i + 1};

    Widget rows(List<Lesson> lessons) => Column(
          children: [
            for (var i = 0; i < lessons.length; i++) ...[
              if (i > 0) const Divider(),
              _LessonRow(
                number: number[lessons[i].id]!,
                lesson: lessons[i],
                state: state,
                signedIn: signedIn,
                unlocked: isAdmin || !signedIn || state.isUnlocked(ordered, lessons[i]),
                onTap: () => _openLesson(
                  context,
                  course: course,
                  lesson: lessons[i],
                  signedIn: signedIn,
                  unlocked: isAdmin || state.isUnlocked(ordered, lessons[i]),
                ),
              ),
            ],
          ],
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('محتوى المقرر'),
        for (final group in course.groups)
          if (group.lessons.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      color: context.colors.surfaceContainerLow,
                      padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 12, 12),
                      child: Row(
                        children: [
                          Expanded(child: Text(group.title, style: context.text.titleMedium)),
                          Text(Fmt.lessons(group.lessons.length), style: context.text.bodySmall),
                          if (group.pdfUrl != null)
                            IconButton(
                              tooltip: 'ملف المجموعة (PDF)',
                              icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                              onPressed: () => openExternal(group.pdfUrl!),
                            ),
                        ],
                      ),
                    ),
                    const Divider(),
                    rows(group.lessons),
                  ],
                ),
              ),
            ),
        if (course.ungroupedLessons.isNotEmpty) Card(child: rows(course.ungroupedLessons)),
      ],
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    required this.number,
    required this.lesson,
    required this.state,
    required this.signedIn,
    required this.unlocked,
    required this.onTap,
  });

  final int number;
  final Lesson lesson;
  final LearningState state;
  final bool signedIn;
  final bool unlocked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    final done = state.isLessonDone(lesson);
    final watched = state.completedLessonIds.contains(lesson.id);

    final Widget badge;
    if (done) {
      badge = CircleAvatar(
        radius: 16,
        backgroundColor: palette.successContainer,
        child: Icon(Icons.check_rounded, size: 18, color: palette.success),
      );
    } else if (!unlocked) {
      badge = CircleAvatar(
        radius: 16,
        backgroundColor: colors.surfaceContainerHigh,
        child: Icon(Icons.lock_outline_rounded, size: 16, color: colors.onSurfaceVariant),
      );
    } else {
      badge = CircleAvatar(
        radius: 16,
        backgroundColor: colors.primaryContainer,
        child: Text('$number', style: context.text.labelMedium?.copyWith(color: colors.onPrimaryContainer)),
      );
    }

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            badge,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.title,
                    style: context.text.titleSmall?.copyWith(
                      color: unlocked ? colors.onSurface : colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      MetaItem(Icons.schedule_rounded, Fmt.duration(lesson.durationSeconds)),
                      for (final quiz in lesson.quizzes)
                        MetaItem(
                          state.passedQuizIds.contains(quiz.id) ? Icons.verified_outlined : Icons.fact_check_outlined,
                          state.passedQuizIds.contains(quiz.id) ? 'اختبار مجتاز' : 'يتبعه اختبار',
                          color: state.passedQuizIds.contains(quiz.id) ? palette.success : colors.secondary,
                        ),
                      if (watched && !done) MetaItem(Icons.pending_outlined, 'بانتظار الاختبار', color: palette.warning),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              unlocked ? Icons.chevron_left_rounded : Icons.lock_outline_rounded,
              size: unlocked ? 24 : 0,
              color: colors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
