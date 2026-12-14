import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand.dart';
import '../quizzes/question_media.dart';

/// Whether this platform can embed the YouTube player (it needs a web view).
bool get canEmbedVideo =>
    kIsWeb ||
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// The lesson video.
///
/// While the video is actually playing, [onWatched] is called about once a
/// second with the amount of video time that went by — so paused, buffering
/// or skipped time is never counted as watched.
class LessonVideo extends StatefulWidget {
  const LessonVideo({super.key, required this.videoId, required this.onWatched, this.startAt = 0});

  final String videoId;
  final int startAt;
  final ValueChanged<double> onWatched;

  @override
  State<LessonVideo> createState() => _LessonVideoState();
}

class _LessonVideoState extends State<LessonVideo> {
  YoutubePlayerController? _controller;
  Timer? _ticker;
  DateTime? _lastTick;

  @override
  void initState() {
    super.initState();
    if (!canEmbedVideo) return;
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      startSeconds: widget.startAt > 0 ? widget.startAt.toDouble() : null,
      params: const YoutubePlayerParams(
        showFullscreenButton: true,
        strictRelatedVideos: true,
        interfaceLanguage: 'ar',
        captionLanguage: 'ar',
      ),
    );
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final controller = _controller;
    if (controller == null) return;
    final now = DateTime.now();
    final previous = _lastTick;
    _lastTick = now;

    if (controller.value.playerState != PlayerState.playing || previous == null) return;
    // Wall-clock time since the last tick, scaled by the playback speed.
    // A long gap means the app was suspended: that time was not watched.
    final elapsed = now.difference(previous).inMilliseconds / 1000;
    if (elapsed <= 0 || elapsed > 3) return;
    final rate = controller.value.playbackRate;
    widget.onWatched(elapsed * (rate > 0 ? rate : 1));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: YoutubePlayer(controller: controller, aspectRatio: 16 / 9, backgroundColor: Colors.black),
      );
    }

    // Desktop platforms without a web view: play in the browser instead.
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: OrnamentSurface(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.smart_display_outlined, size: 48, color: Colors.white),
                  const SizedBox(height: 12),
                  Text(
                    'يُعرض الفيديو في المتصفح على هذا النظام',
                    textAlign: TextAlign.center,
                    style: context.text.titleMedium?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.brass, foregroundColor: Colors.white),
                    onPressed: () => openExternal('https://www.youtube.com/watch?v=${widget.videoId}'),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('مشاهدة الدرس'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
