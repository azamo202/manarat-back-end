import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/providers.dart';
import '../../models/course.dart';
import '../auth/auth_controller.dart';
import '../courses/course_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final courses = ref.watch(coursesProvider);
    final mine = ref.watch(myCoursesProvider);
    final resume = mine.value?.where((c) => c.lastLessonId != null).firstOrNull;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(coursesProvider);
        refreshLearning(ref);
        await ref.read(coursesProvider.future).catchError((_) => const <Course>[]);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          _Hero(signedIn: auth.isSignedIn, firstName: auth.user?.firstName),
          const SizedBox(height: 40),
          ContentBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (resume != null) ...[
                  const SectionTitle('تابع من حيث توقفت'),
                  _ResumeCard(course: resume),
                  const SizedBox(height: 40),
                ],
                const SectionTitle('كيف تسير الدراسة'),
                const _Steps(),
                const SizedBox(height: 40),
                SectionTitle(
                  'البرامج العلمية',
                  trailing: TextButton(onPressed: () => context.go('/courses'), child: const Text('كل المقررات')),
                ),
                AsyncView<List<Course>>(
                  value: courses,
                  onRetry: () => ref.invalidate(coursesProvider),
                  data: (all) {
                    final featured = all.where((c) => c.section == 'homepage').toList();
                    final shown = (featured.isEmpty ? all : featured).take(6).toList();
                    if (shown.isEmpty) {
                      return const EmptyState(
                        icon: Icons.menu_book_outlined,
                        title: 'لا توجد مقررات بعد',
                        message: 'ستظهر البرامج العلمية هنا فور نشرها.',
                      );
                    }
                    return ResponsiveGrid(
                      minItemWidth: 290,
                      maxColumns: 3,
                      children: [for (final course in shown) CourseCard(course: course)],
                    );
                  },
                ),
                const SizedBox(height: 56),
              ],
            ),
          ),
          const _Footer(),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.signedIn, this.firstName});

  final bool signedIn;
  final String? firstName;

  @override
  Widget build(BuildContext context) {
    final wide = Breakpoints.isWide(context);
    final compact = Breakpoints.isCompact(context);

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.brassSoft.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            signedIn && firstName != null ? 'أهلاً بك يا $firstName' : 'منصة علمية مجانية',
            style: context.text.labelMedium?.copyWith(color: AppColors.brassSoft),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'منارة التوحيد والسنة',
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontWeight: FontWeight.w700,
            fontSize: compact ? 38 : 58,
            height: 1.3,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            'تعلّم العقيدة والسنة بدروس مرئية مرتّبة درساً بعد درس، ودوّن ملاحظاتك، ثم اختبر فهمك قبل الانتقال إلى ما بعده.',
            style: context.text.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.82), fontSize: compact ? 15.5 : 17.5),
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brass,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
              ),
              onPressed: () => context.go(signedIn ? '/learning' : '/courses'),
              child: Text(signedIn ? 'متابعة التعلّم' : 'تصفّح المقررات'),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.55)),
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
              ),
              onPressed: () => context.go(signedIn ? '/courses' : '/register'),
              child: Text(signedIn ? 'تصفّح المقررات' : 'أنشئ حسابك'),
            ),
          ],
        ),
      ],
    );

    return OrnamentSurface(
      child: ContentBox(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 44 : 76),
          child: wide
              ? Row(
                  children: [
                    Expanded(child: copy),
                    const SizedBox(width: 48),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.brassSoft.withValues(alpha: 0.45), width: 1.5),
                      ),
                      child: const BrandMark(size: 230),
                    ),
                  ],
                )
              : copy,
        ),
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final percent = (course.progress * 100).round();
    return Panel(
      onTap: () => context.go('/courses/${course.id}/lessons/${course.lastLessonId}'),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(value: course.progress, strokeWidth: 5),
                Center(child: Text('$percent%', style: context.text.labelMedium)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course.title, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  course.lastLessonTitle ?? 'آخر درس',
                  style: context.text.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(Icons.play_circle_fill_rounded, size: 40, color: context.colors.secondary),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps();

  static const _items = [
    ('شاهد الدرس', 'دروس مرئية قصيرة ومرتّبة، تُحفظ مشاهدتك تلقائياً لتكمل من حيث توقفت.', Icons.play_circle_outline_rounded),
    ('دوّن ملاحظاتك', 'لكل درس دفتر خاص بك، تُحفظ فوائده وتعود إليها متى شئت.', Icons.edit_note_rounded),
    ('اختبر فهمك', 'اختبار بعد الدرس يثبّت العلم، وباجتيازه يُفتح لك الدرس التالي.', Icons.fact_check_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return ResponsiveGrid(
      minItemWidth: 250,
      maxColumns: 3,
      children: [
        for (var i = 0; i < _items.length; i++)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 40,
                        height: 1,
                        color: context.colors.secondary,
                      ),
                    ),
                    const Spacer(),
                    Icon(_items[i].$3, color: context.colors.onSurfaceVariant),
                  ],
                ),
                const SizedBox(height: 14),
                Text(_items[i].$1, style: context.text.titleLarge),
                const SizedBox(height: 6),
                Text(
                  _items[i].$2,
                  style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(top: BorderSide(color: context.colors.outlineVariant)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: ContentBox(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 24,
          runSpacing: 12,
          children: [
            const BrandLockup(size: 36, showTagline: true),
            Text('© ${DateTime.now().year} منارة التوحيد والسنة', style: context.text.bodySmall),
          ],
        ),
      ),
    );
  }
}
