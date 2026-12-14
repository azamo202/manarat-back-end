import 'package:material_ui/material_ui.dart';

import '../api/api_exception.dart';
import '../theme/app_theme.dart';

/// Shows a floating message. Replaces whatever message is currently visible.
void showMessage(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final colors = Theme.of(context).colorScheme;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, style: TextStyle(color: error ? colors.onError : colors.onInverseSurface)),
      backgroundColor: error ? colors.error : null,
      duration: Duration(seconds: error ? 5 : 3),
    ));
}

void showError(BuildContext context, Object error) =>
    showMessage(context, ApiException.from(error).display, error: true);

/// Asks the user to confirm an action. Returns `true` only on explicit confirm.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'تأكيد',
  String cancelLabel = 'إلغاء',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(cancelLabel)),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: context.colors.error,
                  foregroundColor: context.colors.onError,
                )
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

enum Tone { neutral, info, success, warning, danger }

/// Compact coloured label ("منشور", "ناجح", …).
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.tone = Tone.neutral, this.icon});

  final String label;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    final (Color background, Color foreground) = switch (tone) {
      Tone.neutral => (colors.surfaceContainerHigh, colors.onSurfaceVariant),
      Tone.info => (colors.primaryContainer, colors.onPrimaryContainer),
      Tone.success => (palette.successContainer, palette.onSuccessContainer),
      Tone.warning => (palette.warningContainer, palette.onWarningContainer),
      Tone.danger => (colors.errorContainer, colors.onErrorContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: foreground), const SizedBox(width: 4)],
          Text(label, style: context.text.labelSmall?.copyWith(color: foreground, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Icon + text pair used for metadata rows ("12 درساً", "20 دقيقة").
class MetaItem extends StatelessWidget {
  const MetaItem(this.icon, this.label, {super.key, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? context.colors.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: tone),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: context.text.bodySmall?.copyWith(color: tone))),
      ],
    );
  }
}

/// Inline banner for notices inside a page.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({super.key, required this.message, this.tone = Tone.info, this.icon, this.action});

  final String message;
  final Tone tone;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    final (Color background, Color foreground, IconData defaultIcon) = switch (tone) {
      Tone.neutral => (colors.surfaceContainer, colors.onSurface, Icons.info_outline_rounded),
      Tone.info => (colors.primaryContainer, colors.onPrimaryContainer, Icons.info_outline_rounded),
      Tone.success => (palette.successContainer, palette.onSuccessContainer, Icons.check_circle_outline_rounded),
      Tone.warning => (palette.warningContainer, palette.onWarningContainer, Icons.schedule_rounded),
      Tone.danger => (colors.errorContainer, colors.onErrorContainer, Icons.error_outline_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(icon ?? defaultIcon, color: foreground, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: context.text.bodyMedium?.copyWith(color: foreground))),
          if (action != null) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}

/// A [FilledButton] that shows a spinner and blocks taps while [busy].
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.onPressed, this.busy = false, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: context.colors.onPrimary),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
              Flexible(child: Text(label)),
            ],
          );
    return FilledButton(onPressed: busy ? null : onPressed, child: child);
  }
}
