import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../models/user.dart';
import 'admin_providers.dart';
import 'widgets/admin_widgets.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  UsersQuery _query = (page: 1, search: '', role: '');

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(adminUsersProvider(_query));
    final filtered = _query.search.isNotEmpty || _query.role.isNotEmpty;

    return PageScroll(
      onRefresh: () async {
        ref.invalidate(adminUsersProvider);
        try {
          await ref.read(adminUsersProvider(_query).future);
        } catch (_) {
          // Shown by the error state.
        }
      },
      children: [
        const PageHeader(title: 'المستخدمون', subtitle: 'الطلاب المسجّلون ومديرو المنصة.'),
        FilterBar(
          search: DebouncedSearchField(
            hint: 'ابحث بالاسم أو البريد أو الجوال أو المدينة…',
            onChanged: (value) => setState(() => _query = (page: 1, search: value, role: _query.role)),
          ),
          filters: [
            AppDropdown<String>(
              value: _query.role,
              items: const [('', 'الجميع'), ('student', 'الطلاب'), ('admin', 'المديرون')],
              onChanged: (value) => setState(() => _query = (page: 1, search: _query.search, role: value)),
            ),
          ],
        ),
        AsyncView<Paged<AppUser>>(
          value: users,
          onRetry: () => ref.invalidate(adminUsersProvider(_query)),
          data: (page) {
            if (page.items.isEmpty) {
              return EmptyState(
                icon: filtered ? Icons.search_off_rounded : Icons.group_outlined,
                title: filtered ? 'لا يوجد مستخدمون مطابقون' : 'لا يوجد مستخدمون بعد',
                message: filtered ? 'جرّب كلمة بحث أخرى أو غيّر التصفية.' : 'يظهر الطلاب هنا فور تسجيلهم.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final user in page.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _UserRow(user: user),
                  ),
                PagerBar(
                  page: page.page,
                  lastPage: page.lastPage,
                  total: page.total,
                  onPage: (value) =>
                      setState(() => _query = (page: value, search: _query.search, role: _query.role)),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Panel(
      onTap: () => context.go('/admin/users/${user.id}'),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 10, 14),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: user.isAdmin ? colors.secondaryContainer : colors.primaryContainer,
            child: Text(
              user.initial,
              style: TextStyle(
                color: user.isAdmin ? colors.onSecondaryContainer : colors.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.fullName,
                        style: context.text.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (user.isAdmin) ...[
                      const SizedBox(width: 8),
                      const StatusPill('مدير', tone: Tone.info, icon: Icons.admin_panel_settings_outlined),
                    ],
                  ],
                ),
                Text(user.email, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    if (user.city.isNotEmpty) MetaItem(Icons.location_on_outlined, user.city),
                    MetaItem(Icons.task_alt_rounded, '${user.completedLessonsCount} درس مكتمل'),
                    MetaItem(Icons.verified_outlined, '${user.passedQuizzesCount} اختبار ناجح'),
                    MetaItem(Icons.event_outlined, Fmt.date(user.createdAt)),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_left_rounded, color: colors.onSurfaceVariant),
        ],
      ),
    );
  }
}
