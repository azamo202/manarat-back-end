import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../auth/auth_controller.dart';

class _Section {
  const _Section(this.path, this.label, this.icon, this.selectedIcon);

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _sections = [
  _Section('/admin', 'نظرة عامة', Icons.dashboard_outlined, Icons.dashboard_rounded),
  _Section('/admin/courses', 'المقررات', Icons.menu_book_outlined, Icons.menu_book_rounded),
  _Section('/admin/quizzes', 'الاختبارات', Icons.fact_check_outlined, Icons.fact_check_rounded),
  _Section('/admin/questions', 'بنك الأسئلة', Icons.quiz_outlined, Icons.quiz_rounded),
  _Section('/admin/results', 'النتائج والتصحيح', Icons.grading_outlined, Icons.grading_rounded),
  _Section('/admin/users', 'المستخدمون', Icons.group_outlined, Icons.group_rounded),
];

/// Navigation frame of the administration area: a fixed side bar on wide
/// screens, an app bar with a drawer on phones and tablets.
class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  /// Index of the section [location] belongs to (longest matching prefix).
  static int indexFor(String location) {
    var best = 0;
    var bestLength = -1;
    for (var i = 0; i < _sections.length; i++) {
      final path = _sections[i].path;
      final matches = location == path || location.startsWith('$path/');
      if (matches && path.length > bestLength) {
        best = i;
        bestLength = path.length;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final selected = indexFor(location);

    if (Breakpoints.isWide(context)) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 256, child: _SideNav(selected: selected)),
              Expanded(child: child),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_sections[selected].label),
        actions: const [_ThemeButton(), SizedBox(width: 8)],
      ),
      drawer: Drawer(
        child: SafeArea(child: _SideNav(selected: selected, inDrawer: true)),
      ),
      body: child,
    );
  }
}

class _SideNav extends ConsumerWidget {
  const _SideNav({required this.selected, this.inDrawer = false});

  final int selected;
  final bool inDrawer;

  void _go(BuildContext context, String path) {
    if (inDrawer) Navigator.of(context).pop();
    context.go(path);
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final sure = await confirm(
      context,
      title: 'تسجيل الخروج',
      message: 'هل تريد تسجيل الخروج من حسابك؟',
      confirmLabel: 'خروج',
    );
    if (sure) await ref.read(authProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final user = ref.watch(authProvider.select((auth) => auth.user));

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: inDrawer ? null : BorderDirectional(end: BorderSide(color: colors.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
            child: InkWell(
              onTap: () => _go(context, '/admin'),
              borderRadius: BorderRadius.circular(12),
              child: const Padding(padding: EdgeInsets.all(4), child: BrandLockup(size: 38)),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 24, top: 4, bottom: 12),
            child: Text(
              'لوحة الإدارة',
              style: context.text.labelMedium?.copyWith(color: colors.secondary),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (var i = 0; i < _sections.length; i++)
                  _NavItem(
                    icon: i == selected ? _sections[i].selectedIcon : _sections[i].icon,
                    label: _sections[i].label,
                    active: i == selected,
                    onTap: () => _go(context, _sections[i].path),
                  ),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              children: [
                _NavItem(
                  icon: Icons.public_rounded,
                  label: 'عرض الموقع',
                  onTap: () => _go(context, '/'),
                ),
                if (!inDrawer) const _ThemeItem(),
                _NavItem(
                  icon: Icons.logout_rounded,
                  label: 'تسجيل الخروج',
                  onTap: () => _logout(context, ref),
                ),
              ],
            ),
          ),
          if (user != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName,
                    style: context.text.labelMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(user.email, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.onTap, this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final foreground = active ? colors.onPrimaryContainer : colors.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: active ? colors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 20, color: foreground),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelLarge?.copyWith(
                      color: foreground,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeItem extends ConsumerWidget {
  const _ThemeItem();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _NavItem(
      icon: dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      label: dark ? 'الوضع الفاتح' : 'الوضع الداكن',
      onTap: () => ref.read(themeModeProvider.notifier).toggle(Theme.of(context).brightness),
    );
  }
}

class _ThemeButton extends ConsumerWidget {
  const _ThemeButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark ? 'الوضع الفاتح' : 'الوضع الداكن',
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
      onPressed: () => ref.read(themeModeProvider.notifier).toggle(Theme.of(context).brightness),
    );
  }
}
