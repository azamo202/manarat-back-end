import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../../models/course.dart';

/// Catalogue card for a course. With [showProgress] it also shows how far
/// the student has got.
class CourseCard extends StatelessWidget {
  const CourseCard({super.key, required this.course, this.showProgress = false});

  final Course course;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final resumeLesson = showProgress ? course.lastLessonId : null;

    return Card(
      child: InkWell(
        onTap: () => context.go('/courses/${course.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                CourseCover(title: course.title, imageUrl: course.coverUrl, seed: course.id),
                if (course.level != null)
                  PositionedDirectional(
                    top: 12,
                    start: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        course.level!,
                        style: context.text.labelSmall?.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(course.title, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (course.teacher != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      course.teacher!,
                      style: context.text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      MetaItem(Icons.play_circle_outline_rounded, Fmt.lessons(course.lessonsCount)),
                      if (course.totalDurationSeconds > 0)
                        MetaItem(Icons.schedule_rounded, Fmt.duration(course.totalDurationSeconds)),
                    ],
                  ),
                  if (showProgress) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(value: course.progress, minHeight: 6),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${course.completedLessonsCount} / ${course.lessonsCount}',
                          style: context.text.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                    if (resumeLesson != null) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () => context.go('/courses/${course.id}/lessons/$resumeLesson'),
                          icon: const Icon(Icons.play_arrow_rounded, size: 20),
                          label: Text(
                            'متابعة: ${course.lastLessonTitle ?? 'آخر درس'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
