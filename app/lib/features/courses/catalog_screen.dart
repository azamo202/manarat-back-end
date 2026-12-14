import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/providers.dart';
import '../../models/course.dart';
import 'course_card.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  String _query = '';
  String? _level;

  @override
  Widget build(BuildContext context) {
    final courses = ref.watch(coursesProvider);

    return PageScroll(
      onRefresh: () async {
        ref.invalidate(coursesProvider);
        await ref.read(coursesProvider.future).catchError((_) => const <Course>[]);
      },
      children: [
        const PageHeader(title: 'المقررات', subtitle: 'اختر مقرراً وابدأ من الدرس الأول.'),
        AsyncView<List<Course>>(
          value: courses,
          onRetry: () => ref.invalidate(coursesProvider),
          data: (all) {
            if (all.isEmpty) {
              return const EmptyState(
                icon: Icons.menu_book_outlined,
                title: 'لا توجد مقررات بعد',
                message: 'ستظهر المقررات هنا فور نشرها.',
              );
            }

            final levels = {for (final c in all) ?c.level}.toList()..sort();
            final needle = _query.trim().toLowerCase();
            final shown = all.where((course) {
              if (_level != null && course.level != _level) return false;
              if (needle.isEmpty) return true;
              return course.title.toLowerCase().contains(needle) ||
                  (course.teacher ?? '').toLowerCase().contains(needle) ||
                  (course.description ?? '').toLowerCase().contains(needle);
            }).toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'ابحث باسم المقرر أو المعلّم…',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                if (levels.length > 1) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('الكل'),
                        selected: _level == null,
                        onSelected: (_) => setState(() => _level = null),
                      ),
                      for (final level in levels)
                        ChoiceChip(
                          label: Text(level),
                          selected: _level == level,
                          onSelected: (_) => setState(() => _level = level),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                if (shown.isEmpty)
                  const EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'لا توجد نتائج',
                    message: 'جرّب كلمة بحث أخرى أو غيّر المستوى.',
                  )
                else
                  ResponsiveGrid(
                    minItemWidth: 290,
                    maxColumns: 3,
                    children: [for (final course in shown) CourseCard(course: course)],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
