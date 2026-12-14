import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../models/admin.dart';
import '../../models/user.dart';
import 'admin_providers.dart';
import 'widgets/admin_widgets.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);

    return PageScroll(
      onRefresh: () async {
        ref.invalidate(adminStatsProvider);
        try {
          await ref.read(adminStatsProvider.future);
        } catch (_) {
          // The error state below already explains what went wrong.
        }
      },
      children: [
        const PageHeader(title: 'نظرة عامة', subtitle: 'ملخّص نشاط المنصة حتى هذه اللحظة.'),
        AsyncView<AdminStats>(
          value: stats,
          onRetry: () => ref.invalidate(adminStatsProvider),
          data: (data) => _Overview(stats: data),
        ),
      ],
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.stats});

  final AdminStats stats;

  @override
  Widget build(BuildContext context) {
    final wide = Breakpoints.isWide(context);
    final chart = _SignupsPanel(days: stats.signups);
    final recent = _RecentUsers(users: stats.recentUsers);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stats.pendingReviews > 0) ...[
          NoticeBanner(
            tone: Tone.warning,
            icon: Icons.grading_rounded,
            message: 'هناك ${stats.pendingReviews} نتيجة فيها إجابات مقالية بانتظار تصحيحك.',
            action: TextButton(
              onPressed: () => context.go('/admin/results?needs_review=1'),
              child: const Text('ابدأ التصحيح'),
            ),
          ),
          const SizedBox(height: 16),
        ],
        ResponsiveGrid(
          minItemWidth: 160,
          maxColumns: 5,
          spacing: 12,
          equalHeights: true,
          children: [
            StatTile(
              icon: Icons.group_outlined,
              label: 'الطلاب',
              value: '${stats.usersCount}',
              caption: 'و${stats.adminsCount} من المديرين',
              onTap: () => context.go('/admin/users'),
            ),
            StatTile(
              icon: Icons.local_fire_department_outlined,
              label: 'متعلّمون نشطون',
              value: '${stats.activeLearners}',
              caption: 'خلال آخر 7 أيام',
              tone: Tone.success,
            ),
            StatTile(
              icon: Icons.menu_book_outlined,
              label: 'المقررات الظاهرة',
              value: '${stats.activeCourses} / ${stats.coursesCount}',
              caption: 'ظاهر للطلاب / الإجمالي',
              onTap: () => context.go('/admin/courses'),
            ),
            StatTile(
              icon: Icons.play_circle_outline_rounded,
              label: 'الدروس',
              value: '${stats.lessonsCount}',
              tone: Tone.info,
            ),
            StatTile(
              icon: Icons.task_alt_rounded,
              label: 'دروس أُتمّت مشاهدتها',
              value: '${stats.totalWatches}',
              caption: 'مجموع إتمامات الطلاب',
              tone: Tone.success,
            ),
            StatTile(
              icon: Icons.fact_check_outlined,
              label: 'الاختبارات المنشورة',
              value: '${stats.publishedQuizzes} / ${stats.totalQuizzes}',
              caption: 'منشور / الإجمالي',
              onTap: () => context.go('/admin/quizzes'),
            ),
            StatTile(
              icon: Icons.assignment_turned_in_outlined,
              label: 'التسليمات',
              value: '${stats.totalSubmissions}',
              caption: 'من ${stats.totalAttempts} محاولة',
              tone: Tone.info,
              onTap: () => context.go('/admin/results'),
            ),
            StatTile(
              icon: Icons.verified_outlined,
              label: 'نسبة النجاح',
              value: stats.totalSubmissions == 0 ? '—' : Fmt.percent(stats.overallPassRate),
              tone: Tone.success,
            ),
            StatTile(
              icon: Icons.speed_rounded,
              label: 'متوسط الدرجات',
              value: stats.totalSubmissions == 0 ? '—' : Fmt.percent(stats.avgScore),
            ),
            StatTile(
              icon: Icons.grading_outlined,
              label: 'بانتظار التصحيح',
              value: '${stats.pendingReviews}',
              tone: stats.pendingReviews > 0 ? Tone.warning : Tone.neutral,
              onTap: () => context.go('/admin/results?needs_review=1'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: chart),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: recent),
            ],
          )
        else ...[
          chart,
          const SizedBox(height: 16),
          recent,
        ],
      ],
    );
  }
}

class _SignupsPanel extends StatelessWidget {
  const _SignupsPanel({required this.days});

  final List<DailyCount> days;

  @override
  Widget build(BuildContext context) {
    final total = days.fold<int>(0, (sum, day) => sum + day.count);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('التسجيلات الجديدة', style: context.text.titleMedium)),
              StatusPill('$total خلال 14 يوماً', tone: Tone.info),
            ],
          ),
          const SizedBox(height: 20),
          if (days.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('لا توجد بيانات.', style: context.text.bodySmall)),
            )
          else
            SizedBox(height: 170, child: _BarChart(days: days)),
        ],
      ),
    );
  }
}

/// Minimal column chart: one bar per day, the count above it and the day of
/// the month below.
class _BarChart extends StatelessWidget {
  const _BarChart({required this.days});

  final List<DailyCount> days;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final peak = days.fold<int>(1, (max, day) => day.count > max ? day.count : max);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final day in days)
          Expanded(
            child: Tooltip(
              message: '${Fmt.pattern('EEEE d MMMM', day.date)}: ${day.count}',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        day.count == 0 ? '' : '${day.count}',
                        style: context.text.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Flexible(
                      child: FractionallySizedBox(
                        heightFactor: day.count == 0 ? 0.02 : (day.count / peak).clamp(0.06, 1).toDouble(),
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 28),
                          decoration: BoxDecoration(
                            color: day.count == 0 ? colors.surfaceContainerHighest : colors.secondary,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${day.date.day}',
                        style: context.text.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RecentUsers extends StatelessWidget {
  const _RecentUsers({required this.users});

  final List<AppUser> users;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('أحدث المسجّلين', style: context.text.titleMedium)),
              TextButton(onPressed: () => context.go('/admin/users'), child: const Text('الكل')),
            ],
          ),
          const SizedBox(height: 4),
          if (users.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('لم يسجّل أحد بعد.', style: context.text.bodySmall)),
            )
          else
            for (final user in users)
              ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => context.go('/admin/users/${user.id}'),
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: context.colors.primaryContainer,
                  child: Text(
                    user.initial,
                    style: TextStyle(color: context.colors.onPrimaryContainer, fontWeight: FontWeight.w700),
                  ),
                ),
                title: Text(user.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  '${user.city.isEmpty ? '—' : user.city} · ${Fmt.date(user.createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
        ],
      ),
    );
  }
}
