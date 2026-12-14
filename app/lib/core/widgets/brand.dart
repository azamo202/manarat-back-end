import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The round Manarat emblem.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: Image.asset(
        'assets/images/logo.jpeg',
        width: size,
        height: size,
        fit: BoxFit.cover,
        semanticLabel: 'شعار منارة التوحيد والسنة',
      ),
    );
  }
}

/// Emblem + wordmark, used in app bars and auth screens.
class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key, this.size = 40, this.color, this.showTagline = false});

  final double size;
  final Color? color;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? context.colors.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: size),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'منارة التوحيد والسنة',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTheme.displayFont,
                  fontWeight: FontWeight.w700,
                  fontSize: size * 0.48,
                  height: 1.2,
                  color: tone,
                ),
              ),
              if (showTagline)
                Text(
                  'علمٌ نافع · منهجٌ راسخ',
                  style: context.text.labelSmall?.copyWith(color: tone.withValues(alpha: 0.7)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Eight-pointed star lattice — the app's signature ornament. Painted, so it
/// stays crisp at any size and costs nothing to download.
class StarLatticePainter extends CustomPainter {
  const StarLatticePainter({required this.color, this.cell = 56, this.strokeWidth = 1});

  final Color color;
  final double cell;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..isAntiAlias = true;

    final outer = cell * 0.5;
    final inner = outer * 0.5412; // ratio of an {8/3} star's inner vertices
    for (var y = 0.0; y < size.height + cell; y += cell) {
      for (var x = 0.0; x < size.width + cell; x += cell) {
        final path = Path();
        for (var i = 0; i < 16; i++) {
          final radius = i.isEven ? outer : inner;
          final angle = i * math.pi / 8;
          final point = Offset(x + radius * math.cos(angle), y + radius * math.sin(angle));
          if (i == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        path.close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(StarLatticePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.cell != cell || oldDelegate.strokeWidth != strokeWidth;
}

/// Navy panel with the star lattice, used behind heroes and course covers.
class OrnamentSurface extends StatelessWidget {
  const OrnamentSurface({super.key, this.child, this.seed = 0, this.borderRadius = BorderRadius.zero});

  final Widget? child;

  /// Varies the tint so neighbouring covers do not look identical.
  final int seed;
  final BorderRadius borderRadius;

  static const _tints = [
    (Color(0xFF1F3550), Color(0xFF14243A)),
    (Color(0xFF2B4A44), Color(0xFF16302B)),
    (Color(0xFF4A3B26), Color(0xFF2B2114)),
    (Color(0xFF34405A), Color(0xFF1B2336)),
  ];

  @override
  Widget build(BuildContext context) {
    final (start, end) = _tints[seed.abs() % _tints.length];
    return ClipRRect(
      borderRadius: borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [start, end]),
        ),
        child: CustomPaint(
          painter: StarLatticePainter(color: AppColors.brassSoft.withValues(alpha: 0.16), cell: 44),
          child: child,
        ),
      ),
    );
  }
}

/// Course cover: the uploaded image when there is one, otherwise an
/// ornamented panel carrying the course title.
class CourseCover extends StatelessWidget {
  const CourseCover({super.key, required this.title, this.imageUrl, this.seed = 0, this.aspectRatio = 16 / 9});

  final String title;
  final String? imageUrl;
  final int seed;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final fallback = OrnamentSurface(
      seed: seed,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: AppTheme.displayFont,
              fontWeight: FontWeight.w700,
              fontSize: 24,
              height: 1.4,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: imageUrl == null
          ? fallback
          : Image.network(
              imageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
              loadingBuilder: (context, child, progress) => progress == null ? child : fallback,
            ),
    );
  }
}
