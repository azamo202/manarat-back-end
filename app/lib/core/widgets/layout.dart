import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Layout breakpoints shared by the whole app.
abstract final class Breakpoints {
  static const double compact = 640;
  static const double medium = 960;
  static const double contentMax = 1180;

  static bool isCompact(BuildContext context) => MediaQuery.sizeOf(context).width < compact;
  static bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= medium;

  /// Horizontal page gutter for the current width.
  static double gutter(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < compact) return 16;
    if (width < medium) return 24;
    return 32;
  }
}

/// Centres page content and caps its width on large screens.
class ContentBox extends StatelessWidget {
  const ContentBox({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.contentMax,
    this.padding,
    this.alignment = Alignment.topCenter,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  /// Where the box sits in the space it is given; bars centre their content.
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding ?? EdgeInsets.symmetric(horizontal: Breakpoints.gutter(context)),
          child: child,
        ),
      ),
    );
  }
}

/// A scrollable page: centred, width-capped, with pull-to-refresh when
/// [onRefresh] is given.
class PageScroll extends StatelessWidget {
  const PageScroll({
    super.key,
    required this.children,
    this.onRefresh,
    this.maxWidth = Breakpoints.contentMax,
    this.topPadding = 24,
  });

  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final double maxWidth;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(top: topPadding, bottom: 48),
      children: [
        ContentBox(
          maxWidth: maxWidth,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ],
    );
    return onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

/// Page title block: an Amiri headline with an optional subtitle and actions.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.actions = const []});

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.headlineLarge),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          heading,
          if (actions.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ),
    );
  }
}

/// Small uppercase-style label above a section.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(color: context.colors.secondary, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: context.text.titleLarge)),
          ?trailing,
        ],
      ),
    );
  }
}

/// Bordered surface used for every panel in the app.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.onTap, this.color});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Card(
      color: color,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// Lays children out in equal-width columns that collapse on narrow screens.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    required this.children,
    this.minItemWidth = 280,
    this.spacing = 16,
    this.maxColumns = 4,
    this.equalHeights = false,
  });

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;
  final int maxColumns;

  /// Stretches the items of each row to the tallest one. Only for children
  /// that can report an intrinsic height (no `LayoutBuilder` inside).
  final bool equalHeights;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = ((width + spacing) / (minItemWidth + spacing)).floor().clamp(1, maxColumns);
        final itemWidth = (width - spacing * (columns - 1)) / columns;
        if (!equalHeights) {
          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [for (final child in children) SizedBox(width: itemWidth, child: child)],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var start = 0; start < children.length; start += columns)
              Padding(
                padding: EdgeInsets.only(top: start == 0 ? 0 : spacing),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = start; i < start + columns && i < children.length; i++) ...[
                        if (i > start) SizedBox(width: spacing),
                        SizedBox(width: itemWidth, child: children[i]),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
