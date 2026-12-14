import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';

/// Digits-only input for counts, points and durations.
final digitsOnly = <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly];

/// A headline number with its label; optionally tappable.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.caption,
    this.tone = Tone.neutral,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? caption;
  final Tone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    final accent = switch (tone) {
      Tone.neutral => colors.secondary,
      Tone.info => colors.primary,
      Tone.success => palette.success,
      Tone.warning => palette.warning,
      Tone.danger => colors.error,
    };
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium?.copyWith(color: colors.onSurfaceVariant),
                ),
              ),
              if (onTap != null) Icon(Icons.chevron_left_rounded, size: 20, color: colors.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: context.text.headlineMedium?.copyWith(fontFamily: AppTheme.bodyFont, height: 1.2),
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 4),
            Text(caption!, style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ],
      ),
    );
  }
}

/// Previous / next controls under a paginated list.
class PagerBar extends StatelessWidget {
  const PagerBar({
    super.key,
    required this.page,
    required this.lastPage,
    required this.total,
    required this.onPage,
  });

  final int page;
  final int lastPage;
  final int total;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    if (lastPage <= 1) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text('الإجمالي: $total', style: context.text.bodySmall, textAlign: TextAlign.center),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton.outlined(
            tooltip: 'الصفحة السابقة',
            onPressed: page > 1 ? () => onPage(page - 1) : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('صفحة $page من $lastPage  ·  الإجمالي $total', style: context.text.labelMedium),
          ),
          IconButton.outlined(
            tooltip: 'الصفحة التالية',
            onPressed: page < lastPage ? () => onPage(page + 1) : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
        ],
      ),
    );
  }
}

/// Search box that reports the query once typing pauses.
class DebouncedSearchField extends StatefulWidget {
  const DebouncedSearchField({super.key, required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<DebouncedSearchField> createState() => _DebouncedSearchFieldState();
}

class _DebouncedSearchFieldState extends State<DebouncedSearchField> {
  final _controller = TextEditingController();
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), () => widget.onChanged(value.trim()));
    setState(() {});
  }

  void _clear() {
    _timer?.cancel();
    _controller.clear();
    widget.onChanged('');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: _changed,
      onSubmitted: (value) {
        _timer?.cancel();
        widget.onChanged(value.trim());
      },
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(tooltip: 'مسح', icon: const Icon(Icons.close_rounded, size: 18), onPressed: _clear),
      ),
    );
  }
}

/// Labelled drop-down that follows the look of the text fields.
class AppDropdown<T extends Object> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.label,
    this.hint,
    this.errorText,
  });

  final String? label;
  final T? value;
  final List<(T value, String label)> items;
  final ValueChanged<T>? onChanged;
  final String? hint;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final current = items.any((item) => item.$1 == value) ? value : null;
    final field = DropdownButtonFormField<T>(
      key: ValueKey<Object?>(current),
      initialValue: current,
      isExpanded: true,
      hint: hint == null ? null : Text(hint!, overflow: TextOverflow.ellipsis),
      decoration: InputDecoration(errorText: errorText),
      items: [
        for (final (itemValue, itemLabel) in items)
          DropdownMenuItem<T>(
            value: itemValue,
            child: Text(itemLabel, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged == null
          ? null
          : (selected) {
              if (selected != null) onChanged!(selected);
            },
    );
    if (label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(label!, style: context.text.labelLarge),
        ),
        field,
      ],
    );
  }
}

/// Filter controls above a list: stacked on phones, side by side otherwise.
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.search, this.filters = const []});

  final Widget search;
  final List<Widget> filters;

  @override
  Widget build(BuildContext context) {
    if (filters.isEmpty) {
      return Padding(padding: const EdgeInsets.only(bottom: 16), child: search);
    }
    final compact = Breakpoints.isCompact(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                search,
                for (final filter in filters) ...[const SizedBox(height: 10), filter],
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: search),
                for (final filter in filters) ...[const SizedBox(width: 12), Expanded(flex: 2, child: filter)],
              ],
            ),
    );
  }
}

/// Shows [builder] as a centred dialog on large screens and full-screen on
/// phones. Dismissed only through its own buttons, so no work is lost by a
/// stray tap outside.
Future<T?> showAdminDialog<T>(BuildContext context, {required WidgetBuilder builder, double maxWidth = 620}) {
  final compact = Breakpoints.isCompact(context);
  return showDialog<T>(
    context: context,
    barrierDismissible: false,
    builder: (context) => compact
        ? Dialog.fullscreen(child: SafeArea(child: builder(context)))
        : Dialog(
            insetPadding: const EdgeInsets.all(24),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: builder(context),
            ),
          ),
  );
}

/// Title bar + scrolling body + action row for [showAdminDialog].
class DialogFrame extends StatelessWidget {
  const DialogFrame({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.busy = false,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;

  /// Blocks closing while a request is running.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final compact = Breakpoints.isCompact(context);
    final body = SingleChildScrollView(padding: const EdgeInsets.all(20), child: child);
    return Column(
      mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(title, style: context.text.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              IconButton(
                tooltip: 'إغلاق',
                onPressed: busy ? null : () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        const Divider(),
        if (compact) Expanded(child: body) else Flexible(child: body),
        if (actions.isNotEmpty) ...[
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: actions,
            ),
          ),
        ],
      ],
    );
  }
}

const imageExtensions = ['jpg', 'jpeg', 'png', 'gif', 'webp'];
const pdfExtensions = ['pdf'];
const questionMediaExtensions = [
  ...imageExtensions,
  'mp3', 'wav', 'ogg', 'm4a', // audio
  'mp4', 'webm', 'mov', // video
];

/// Lets the user pick one file and loads it in memory, ready for upload.
/// Returns `null` when the user cancels. Throws a readable message when the
/// file is too large or cannot be read.
Future<UploadFile?> pickUpload({required List<String> extensions, required int maxMegabytes}) async {
  final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: extensions);
  if (file == null) return null;
  return _load(file, extensions: extensions, maxMegabytes: maxMegabytes);
}

/// Multi-file variant of [pickUpload].
Future<List<UploadFile>> pickUploads({required List<String> extensions, required int maxMegabytes}) async {
  final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: extensions);
  return [for (final file in files) await _load(file, extensions: extensions, maxMegabytes: maxMegabytes)];
}

Future<UploadFile> _load(PlatformFile file, {required List<String> extensions, required int maxMegabytes}) async {
  final name = file.name;
  final dot = name.lastIndexOf('.');
  final extension = dot == -1 ? '' : name.substring(dot + 1).toLowerCase();
  if (!extensions.contains(extension)) {
    throw FileProblem('نوع الملف «$name» غير مدعوم. الأنواع المسموحة: ${extensions.join('، ')}.');
  }
  final List<int> bytes;
  try {
    bytes = await file.readAsBytes();
  } catch (_) {
    throw FileProblem('تعذّرت قراءة الملف «$name».');
  }
  if (bytes.length > maxMegabytes * 1024 * 1024) {
    throw FileProblem('حجم الملف «$name» أكبر من $maxMegabytes ميغابايت.');
  }
  return UploadFile(name: name, bytes: bytes);
}

/// A file the user picked cannot be used; [message] says why.
class FileProblem implements Exception {
  const FileProblem(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Readable text for anything thrown while picking a file.
String fileProblemText(Object error) =>
    error is FileProblem ? error.message : 'تعذّر فتح نافذة اختيار الملفات على هذا الجهاز.';

/// One optional attachment of a form (cover image, PDF…): shows whether a
/// file exists, lets the user replace it or ask for its removal.
class FileField extends StatelessWidget {
  const FileField({
    super.key,
    required this.label,
    required this.icon,
    required this.picked,
    required this.hasExisting,
    required this.removeExisting,
    required this.onPick,
    required this.onClearPicked,
    required this.onToggleRemove,
    this.helper,
  });

  final String label;
  final IconData icon;

  /// File chosen in this session, not uploaded yet.
  final UploadFile? picked;

  /// Whether the server already stores a file for this field.
  final bool hasExisting;

  /// Whether the stored file is marked for removal.
  final bool removeExisting;
  final VoidCallback onPick;
  final VoidCallback onClearPicked;
  final ValueChanged<bool> onToggleRemove;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final String status;
    if (picked != null) {
      status = picked!.name;
    } else if (hasExisting) {
      status = removeExisting ? 'سيُحذف الملف الحالي عند الحفظ' : 'يوجد ملف محفوظ';
    } else {
      status = 'لا يوجد ملف';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(label, style: context.text.labelLarge),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20, color: colors.onSurfaceVariant),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      status,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium?.copyWith(
                        color: picked != null ? colors.onSurface : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: onPick,
                    icon: const Icon(Icons.upload_file_rounded, size: 18),
                    label: Text(picked != null || hasExisting ? 'استبدال الملف' : 'اختيار ملف'),
                  ),
                  if (picked != null)
                    TextButton(onPressed: onClearPicked, child: const Text('إلغاء الاختيار'))
                  else if (hasExisting)
                    TextButton(
                      onPressed: () => onToggleRemove(!removeExisting),
                      child: Text(removeExisting ? 'التراجع عن الحذف' : 'حذف الملف الحالي'),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (helper != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(helper!, style: context.text.bodySmall),
          ),
      ],
    );
  }
}

/// "Back to …" link shown above the title of a detail page.
class BackLink extends StatelessWidget {
  const BackLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
        label: Text(label),
      ),
    );
  }
}

/// Horizontal bar with a label and a value, used for small distributions.
class LabeledBar extends StatelessWidget {
  const LabeledBar({super.key, required this.label, required this.fraction, required this.trailing, this.color});

  final String label;

  /// 0..1
  final double fraction;
  final String trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            child: Text(label, style: context.text.labelMedium, textDirection: TextDirection.ltr),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: fraction.clamp(0, 1).toDouble(),
                minHeight: 10,
                color: color ?? context.colors.secondary,
              ),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(trailing, style: context.text.labelMedium, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}
