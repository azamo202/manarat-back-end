import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/providers.dart';
import '../../models/course.dart';
import '../../models/quiz.dart';
import '../courses/course_card.dart';
import '../quizzes/result_tile.dart';

/// "تعلّمي": the courses the student has started and their latest results.
class LearningScreen extends ConsumerWidget {
  const LearningScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(myCoursesProvider);
    final results = ref.watch(myResultsProvider);

    return PageScroll(
      onRefresh: () async {
        refreshLearning(ref);
        await ref.read(myCoursesProvider.future).catchError((_) => const <Course>[]);
      },
      children: [
        const PageHeader(title: 'تعلّمي', subtitle: 'مقرراتك الجارية وآخر نتائجك.'),
        AsyncView<List<Course>>(
          value: courses,
          onRetry: () => ref.invalidate(myCoursesProvider),
          data: (courses) {
            if (courses.isEmpty) {
              return EmptyState(
                icon: Icons.school_outlined,
                title: 'لم تبدأ أي مقرر بعد',
                message: 'اختر مقرراً من القائمة وشاهد درسك الأول ليظهر تقدّمك هنا.',
                actionLabel: 'تصفّح المقررات',
                onAction: () => context.go('/courses'),
              );
            }
            return ResponsiveGrid(
              minItemWidth: 290,
              maxColumns: 3,
              children: [for (final course in courses) CourseCard(course: course, showProgress: true)],
            );
          },
        ),
        if (results.value case Paged<QuizResult>(:final items) when items.isNotEmpty) ...[
          const SizedBox(height: 40),
          SectionTitle(
            'آخر نتائج الاختبارات',
            trailing: TextButton(onPressed: () => context.go('/quizzes'), child: const Text('كل الاختبارات')),
          ),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < items.length && i < 5; i++) ...[
                  if (i > 0) const Divider(),
                  ResultTile(result: items[i]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
