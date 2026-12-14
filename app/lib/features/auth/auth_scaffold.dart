import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/layout.dart';

/// Shared frame of the sign-in and sign-up screens: an ornamented brand
/// panel beside the form on wide screens, stacked above it on phones.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.title, required this.subtitle, required this.form});

  final String title;
  final String subtitle;
  final Widget form;

  @override
  Widget build(BuildContext context) {
    final wide = Breakpoints.isWide(context);

    final formPane = Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: Breakpoints.gutter(context), vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!wide) ...[
                const Center(child: BrandMark(size: 72)),
                const SizedBox(height: 24),
              ],
              Text(title, style: context.text.headlineLarge),
              const SizedBox(height: 6),
              Text(subtitle, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
              const SizedBox(height: 28),
              form,
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      appBar: wide
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: 'الرئيسية',
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: () => context.go('/'),
              ),
            ),
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: OrnamentSurface(
                      child: Padding(
                        padding: const EdgeInsets.all(56),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              onTap: () => context.go('/'),
                              borderRadius: BorderRadius.circular(12),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: BrandLockup(size: 52, color: Colors.white, showTagline: true),
                              ),
                            ),
                            const Spacer(),
                            const Text(
                              'طلبُ العلم\nطريقٌ إلى الجنة',
                              style: TextStyle(
                                fontFamily: AppTheme.displayFont,
                                fontWeight: FontWeight.w700,
                                fontSize: 46,
                                height: 1.5,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'دروس مرئية مرتّبة، ملاحظات خاصة بك، واختبارات تقيس ما تعلّمته — في مكان واحد.',
                              style: context.text.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.78)),
                            ),
                            const Spacer(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(flex: 6, child: formPane),
                ],
              )
            : formPane,
      ),
    );
  }
}
