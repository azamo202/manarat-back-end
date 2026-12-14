import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../data/providers.dart';
import '../../models/user.dart';
import '../auth/auth_controller.dart';

class _Destination {
  const _Destination(this.path, this.label, this.icon, this.selectedIcon);

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _home = _Destination('/', 'الرئيسية', Icons.home_outlined, Icons.home_rounded);
const _courses = _Destination('/courses', 'المقررات', Icons.menu_book_outlined, Icons.menu_book_rounded);
const _learning = _Destination('/learning', 'تعلّمي', Icons.school_outlined, Icons.school_rounded);
const _quizzes = _Destination('/quizzes', 'الاختبارات', Icons.fact_check_outlined, Icons.fact_check_rounded);
const _profile = _Destination('/profile', 'حسابي', Icons.person_outline_rounded, Icons.person_rounded);
const _login = _Destination('/login', 'الدخول', Icons.login_rounded, Icons.login_rounded);

/// Navigation frame of the student area: a top bar on wide screens, a bottom
/// bar on phones.
class StudentShell extends ConsumerWidget {
  const StudentShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static int indexFor(String location, List<String> paths) {
    var best = 0;
    var bestLength = -1;
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      final matches = path == '/' ? location == '/' : (location == path || location.startsWith('$path/'));
      if (matches && path.length > bestLength) {
        best = i;
        bestLength = path.length;
      }
    }
    // Screens that belong to the account tab but live at their own path.
    if (bestLength == -1 && location.startsWith('/notifications')) {
      final profile = paths.indexOf('/profile');
      if (profile != -1) return profile;
    }
    return bestLength == -1 ? -1 : best;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final wide = Breakpoints.isWide(context);
    final signedIn = auth.isSignedIn;

    final destinations = signedIn
        ? (wide ? const [_home, _courses, _learning, _quizzes] : const [_home, _courses, _learning, _quizzes, _profile])
        : (wide ? const [_home, _courses] : const [_home, _courses, _login]);
    final selected = indexFor(location, [for (final d in destinations) d.path]);

    if (wide) {
      return Scaffold(
        body: Column(
          children: [
            _TopBar(destinations: destinations, selected: selected, user: auth.user),
            Expanded(child: child),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: InkWell(
          onTap: () => context.go('/'),
          borderRadius: BorderRadius.circular(10),
          child: const BrandLockup(size: 34),
        ),
        actions: [
          const _ThemeToggle(),
          if (signedIn) const _NotificationsButton(),
          if (auth.isAdmin)
            IconButton(
              tooltip: 'لوحة الإدارة',
              icon: const Icon(Icons.admin_panel_settings_outlined),
              onPressed: () => context.go('/admin'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected < 0 ? 0 : selected,
        onDestinationSelected: (index) => context.go(destinations[index].path),
        destinations: [
          for (final d in destinations)
            NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.destinations, required this.selected, required this.user});

  final List<_Destination> destinations;
  final int selected;
  final AppUser? user;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.surface,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 72,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.outlineVariant))),
          child: ContentBox(
            alignment: Alignment.center,
            child: Row(
              children: [
                InkWell(
                  onTap: () => context.go('/'),
                  borderRadius: BorderRadius.circular(12),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                    child: BrandLockup(size: 40),
                  ),
                ),
                const SizedBox(width: 32),
                for (var i = 0; i < destinations.length; i++)
                  _TopLink(destination: destinations[i], active: i == selected),
                const Spacer(),
                const _ThemeToggle(),
                if (user != null) ...[
                  const _NotificationsButton(),
                  if (user!.isAdmin) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/admin'),
                      icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
                      label: const Text('لوحة الإدارة'),
                    ),
                  ],
                  const SizedBox(width: 12),
                  _AccountMenu(user: user!),
                ] else ...[
                  const SizedBox(width: 8),
                  TextButton(onPressed: () => context.go('/login'), child: const Text('تسجيل الدخول')),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: () => context.go('/register'), child: const Text('إنشاء حساب')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopLink extends StatelessWidget {
  const _TopLink({required this.destination, required this.active});

  final _Destination destination;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: () => context.go(destination.path),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                destination.label,
                style: context.text.labelLarge?.copyWith(
                  color: active ? colors.primary : colors.onSurfaceVariant,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 2.5,
                width: active ? 22 : 0,
                decoration: BoxDecoration(color: colors.secondary, borderRadius: BorderRadius.circular(2)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeToggle extends ConsumerWidget {
  const _ThemeToggle();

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

class _NotificationsButton extends ConsumerWidget {
  const _NotificationsButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(notificationsProvider.select((feed) => feed.value?.unreadCount ?? 0));
    return IconButton(
      tooltip: 'الإشعارات',
      onPressed: () => context.go('/notifications'),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 99 ? '99+' : '$unread'),
        child: const Icon(Icons.notifications_none_rounded),
      ),
    );
  }
}

class _AccountMenu extends ConsumerWidget {
  const _AccountMenu({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      tooltip: 'الحساب',
      position: PopupMenuPosition.under,
      onSelected: (value) async {
        if (value == 'profile') {
          context.go('/profile');
        } else if (value == 'logout') {
          final sure = await confirm(
            context,
            title: 'تسجيل الخروج',
            message: 'هل تريد تسجيل الخروج من حسابك؟',
            confirmLabel: 'خروج',
          );
          if (sure) await ref.read(authProvider.notifier).logout();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user.fullName, style: context.text.titleSmall?.copyWith(color: context.colors.onSurface)),
              Text(user.email, style: context.text.bodySmall),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'profile',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.person_outline_rounded),
            title: Text('حسابي'),
          ),
        ),
        const PopupMenuItem(
          value: 'logout',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout_rounded),
            title: Text('تسجيل الخروج'),
          ),
        ),
      ],
      child: UserAvatar(user: user),
    );
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, this.radius = 19});

  final AppUser user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: context.colors.primary,
      child: Text(
        user.initial,
        style: TextStyle(
          color: context.colors.onPrimary,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.85,
          height: 1.2,
        ),
      ),
    );
  }
}
