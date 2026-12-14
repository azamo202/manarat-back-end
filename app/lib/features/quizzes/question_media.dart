import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../models/quiz.dart';

/// Opens [url] in the browser / an external app. Returns `false` on failure.
Future<bool> openExternal(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Attachments of a question: images inline, audio and video as links that
/// open in the device's own player.
class QuestionMediaView extends StatelessWidget {
  const QuestionMediaView({super.key, required this.media});

  final List<QuestionMedia> media;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final item in media)
            if (item.isImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320, maxWidth: 560),
                  child: Image.network(
                    item.url,
                    fit: BoxFit.contain,
                    semanticLabel: item.altText ?? 'صورة السؤال',
                    errorBuilder: (context, _, _) => Container(
                      width: 220,
                      height: 120,
                      alignment: Alignment.center,
                      color: context.colors.surfaceContainer,
                      child: Text('تعذّر تحميل الصورة', style: context.text.bodySmall),
                    ),
                  ),
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: () => openExternal(item.url),
                icon: Icon(item.type == 'audio' ? Icons.headphones_rounded : Icons.smart_display_outlined, size: 20),
                label: Text(item.type == 'audio' ? 'تشغيل المقطع الصوتي' : 'تشغيل المقطع المرئي'),
              ),
        ],
      ),
    );
  }
}
