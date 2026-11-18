import 'dart:ui';

import 'package:cupertino_ui/cupertino_ui.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import 'ios_tap_button.dart';
import 'screen_transition.dart';

class MiniMusicPlayer extends StatelessWidget {
  const MiniMusicPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final file = state.playingAudioFile;
    if (file == null) return const SizedBox.shrink();

    final accent = state.accentColorFor(context);
    final posSec = state.audioPosition.inSeconds.toDouble();
    final durSec = state.audioDuration.inSeconds > 0
        ? state.audioDuration.inSeconds.toDouble()
        : (file.duration ?? 1).clamp(1.0, 86400.0);
    final ratio = (posSec / durSec).clamp(0.0, 1.0);
    final title = (file.title?.isNotEmpty == true) ? file.title! : file.fileName;
    final artist = file.artist ?? '';

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppPalette.glassBar(context),
            border: Border(
              bottom: BorderSide(color: AppPalette.border(context), width: 0.5),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IosTapButton(
                    onPressed: () {
                      final cid = state.playingAudioChatId;
                      if (cid != null) {
                        state.playAudioFile(cid, file);
                      }
                    },
                    padding: const EdgeInsets.all(6),
                    backgroundColor: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                    child: state.audioLoading
                        ? CupertinoActivityIndicator(radius: 9, color: accent)
                        : Icon(
                            state.audioIsPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                            size: 18,
                            color: accent,
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppPalette.textPrimary(context),
                          ),
                        ),
                        if (artist.isNotEmpty)
                          Text(
                            artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppPalette.textSecondary(context),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${formatDurationSec(posSec)} / ${formatDurationSec(durSec)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppPalette.textSecondary(context),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IosTapButton(
                    onPressed: state.stopAudio,
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      CupertinoIcons.xmark,
                      size: 16,
                      color: AppPalette.textSecondary(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 3,
                  child: Stack(
                    children: [
                      Container(color: AppPalette.border(context)),
                      FractionallySizedBox(
                        widthFactor: ratio,
                        child: Container(color: accent),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
