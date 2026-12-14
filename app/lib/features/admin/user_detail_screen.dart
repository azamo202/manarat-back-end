import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/admin_api.dart';
import '../../models/admin.dart';
import '../../models/user.dart';
import '../auth/auth_controller.dart';
import 'admin_providers.dart';
import 'results_screen.dart';
import 'widgets/admin_widgets.dart';

class AdminUserDetailScreen extends ConsumerStatefulWidget {
  const AdminUserDetailScreen({super.key, required this.userId});

  final int userId;

  @override
  ConsumerState<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends ConsumerState<AdminUserDetailScreen> {
  bool _busy = false;

  Future<void> _setRole(AppUser user, {required bool admin}) async {
    final sure = await confirm(
      context,
      title: admin ? 'ترقية إلى مدير' : 'سحب صلاحيات المدير',
      message: admin
          ? 'سيتمكن «${user.fullName}» من إدارة المقررات والاختبارات والمستخدمين كافة. هل تريد المتابعة؟'
          : 'سيعود «${user.fullName}» حساباً عادياً بلا صلاحيات إدارية. هل تريد المتابعة؟',
      confirmLabel: admin ? 'ترقية' : 'سحب الصلاحيات',
      destructive: !admin,
    );
    if (!sure || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      final message = await ref.read(adminApiProvider).setUserRole(user.id, isAdmin: admin);
      if (!mounted) return;
      showMessage(context, message);
      ref
        ..invalidate(adminUserProvider(user.id))
        ..invalidate(adminUsersProvider)
        ..invalidate(adminStatsProvider);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(AppUser user) async {
    final sure = await confirm(
      context,
      title: 'حذف الحساب',
      message: 'سيُحذف حساب «${user.fullName}» مع تقدّمه في الدروس ونتائج اختباراته. لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف نهائي',
      destructive: true,
    );
    if (!sure || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      final message = await ref.read(adminApiProvider).deleteUser(user.id);
      if (!mounted) return;
      showMessage(context, message);
      ref
        ..invalidate(adminUsersProvider)
        ..invalidate(adminStatsProvider)
        ..invalidate(adminResultsProvider);
      context.go('/admin/users');
    } catch (error) {
      if (mounted) {
        showError(context, error);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(adminUserProvider(widget.userId));

    return PageScroll(
      topPadding: 12,
      maxWidth: 980,
      onRefresh: () async {
        ref.invalidate(adminUserProvider(widget.userId));
        try {
          await ref.read(adminUserProvider(widget.userId).future);
        } catch (_) {
          // Shown by the error state.
        }
      },
      children: [
        BackLink(label: 'كل المستخدمين', onTap: () => context.go('/admin/users')),
        AsyncView<AdminUserDetail>(
          value: detail,
          onRetry: () => ref.invalidate(adminUserProvider(widget.userId)),
          data: _content,
        ),
      ],
    );
  }

  Widget _content(AdminUserDetail detail) {
    final user = detail.user;
    final colors = context.colors;
    final isSelf = ref.watch(authProvider.select((auth) => auth.user?.id)) == user.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: colors.primary,
                    child: Text(
                      user.initial,
                      style: TextStyle(color: colors.onPrimary, fontWeight: FontWeight.w700, fontSize: 22),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.fullName,
                          style: context.text.headlineSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            StatusPill(
                              user.isAdmin ? 'مدير' : 'طالب',
                              tone: user.isAdmin ? Tone.info : Tone.neutral,
                              icon: user.isAdmin ? Icons.admin_panel_settings_outlined : Icons.school_outlined,
                            ),
                            if (isSelf) const StatusPill('حسابك', tone: Tone.success),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              Wrap(
                spacing: 24,
                runSpacing: 12,
                children: [
                  _Fact(icon: Icons.mail_outline_rounded, label: 'البريد الإلكتروني', value: user.email, ltr: true),
                  _Fact(icon: Icons.phone_outlined, label: 'الجوال', value: user.phoneNumber, ltr: true),
                  _Fact(icon: Icons.location_on_outlined, label: 'المدينة', value: user.city),
                  _Fact(icon: Icons.event_outlined, label: 'تاريخ التسجيل', value: Fmt.date(user.createdAt)),
                ],
              ),
              const SizedBox(height: 16),
              if (isSelf)
                const NoticeBanner(
                  tone: Tone.neutral,
                  message: 'لا يمكنك تغيير صلاحيات حسابك الحالي أو حذفه من هنا.',
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (user.isAdmin)
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _setRole(user, admin: false),
                        icon: const Icon(Icons.remove_moderator_outlined, size: 18),
                        label: const Text('سحب صلاحيات المدير'),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _setRole(user, admin: true),
                        icon: const Icon(Icons.add_moderator_outlined, size: 18),
                        label: const Text('ترقية إلى مدير'),
                      ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.error,
                        side: BorderSide(color: colors.error.withValues(alpha: 0.5)),
                      ),
                      onPressed: _busy ? null : () => _delete(user),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('حذف الحساب'),
                    ),
                    if (_busy)
                      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const SectionTitle('التقدّم في المقررات'),
        if (detail.courses.isEmpty)
          const Panel(child: Text('لم يبدأ أي مقرر بعد.'))
        else
          ResponsiveGrid(
            minItemWidth: 280,
            maxColumns: 3,
            spacing: 12,
            children: [for (final course in detail.courses) _CourseProgressTile(progress: course)],
          ),
        const SizedBox(height: 28),
        SectionTitle(
          'نتائج الاختبارات',
          trailing: detail.results.isEmpty
              ? null
              : TextButton(
                  onPressed: () => context.go('/admin/results?user_id=${user.id}'),
                  child: const Text('عرض الكل'),
                ),
        ),
        if (detail.results.isEmpty)
          const Panel(child: Text('لم يسلّم أي اختبار بعد.'))
        else
          for (final result in detail.results)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ResultRow(result: result, showStudent: false),
            ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value, this.ltr = false});

  final IconData icon;
  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: context.colors.onSurfaceVariant),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: context.text.bodySmall),
                SelectableText(
                  value.isEmpty ? '—' : value,
                  style: context.text.titleSmall,
                  textDirection: ltr ? TextDirection.ltr : null,
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseProgressTile extends StatelessWidget {
  const _CourseProgressTile({required this.progress});

  final UserCourseProgress progress;

  @override
  Widget build(BuildContext context) {
    final started = progress.startedLessons;
    final fraction = started == 0 ? 0.0 : (progress.completedLessons / started).clamp(0, 1).toDouble();
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(progress.courseTitle, style: context.text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(value: fraction, minHeight: 6),
          ),
          const SizedBox(height: 8),
          Text(
            'أتمّ ${progress.completedLessons} من ${progress.startedLessons} درساً بدأها',
            style: context.text.bodySmall,
          ),
          if (progress.lastActivityAt != null)
            Text('آخر نشاط: ${Fmt.dateTime(progress.lastActivityAt)}', style: context.text.bodySmall),
        ],
      ),
    );
  }
}
