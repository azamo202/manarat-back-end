import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/providers.dart';
import '../../data/student_api.dart';
import '../../models/user.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _marked = false;

  /// Opening the list is what "reads" the notifications: once they are on
  /// screen, tell the server and clear the badge.
  void _markRead(NotificationFeed feed) {
    if (_marked || feed.unreadCount == 0) return;
    _marked = true;
    unawaited(() async {
      try {
        await ref.read(studentApiProvider).markNotificationsRead();
        if (mounted) ref.invalidate(notificationsProvider);
      } catch (_) {
        // Not critical: the badge simply stays until the next visit.
        _marked = false;
      }
    }());
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(notificationsProvider);
    if (feed.hasValue) _markRead(feed.value!);

    return PageScroll(
      maxWidth: 760,
      onRefresh: () async {
        ref.invalidate(notificationsProvider);
        await ref
            .read(notificationsProvider.future)
            .catchError((_) => const NotificationFeed(unreadCount: 0, items: []));
      },
      children: [
        const PageHeader(title: 'الإشعارات'),
        AsyncView<NotificationFeed>(
          value: feed,
          onRetry: () => ref.invalidate(notificationsProvider),
          data: (feed) {
            if (feed.items.isEmpty) {
              return const EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'لا توجد إشعارات',
                message: 'ستصلك هنا نتائج اختباراتك وما يستجد.',
              );
            }
            return Card(
              child: Column(
                children: [
                  for (var i = 0; i < feed.items.length; i++) ...[
                    if (i > 0) const Divider(),
                    _NotificationRow(item: feed.items[i]),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item});

  final AppNotification item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    final (IconData icon, Color tone) = switch (item.type) {
      'quiz_passed' => (Icons.verified_outlined, palette.success),
      'quiz_failed' => (Icons.replay_circle_filled_outlined, palette.warning),
      _ => (Icons.notifications_none_rounded, colors.secondary),
    };
    final target =
        item.quizId != null && item.resultId != null ? '/quizzes/${item.quizId}/results/${item.resultId}' : null;

    return InkWell(
      onTap: target == null ? null : () => context.go(target),
      child: Container(
        color: item.read ? null : colors.primaryContainer.withValues(alpha: 0.3),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: tone.withValues(alpha: 0.14),
              child: Icon(icon, size: 20, color: tone),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title, style: context.text.titleSmall),
                  if (item.message.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(item.message, style: context.text.bodyMedium),
                  ],
                  const SizedBox(height: 4),
                  Text(Fmt.dateTime(item.createdAt), style: context.text.bodySmall),
                ],
              ),
            ),
            if (target != null) Icon(Icons.chevron_left_rounded, color: colors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
