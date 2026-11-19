import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import 'nova_icons.dart';
import 'nova_tap_button.dart';
import 'screen_transition.dart';

class MiniMusicPlayer extends StatelessWidget {
  final EdgeInsetsGeometry margin;

  const MiniMusicPlayer({
    super.key,
    this.margin = const EdgeInsets.fromLTRB(12, 4, 12, 6),
  });

  static const List<double> _speeds = [0.5, 0.75, 1.0, 1.5, 2.0];

  String _speedLabel(double speed) {
    if ((speed - 1.0).abs() < 0.01) return '1x';
    if ((speed - 0.75).abs() < 0.01) return '0.75x';
    if ((speed - 0.5).abs() < 0.01) return '0.5x';
    if ((speed - 1.5).abs() < 0.01) return '1.5x';
    return '2x';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final file = state.playingAudioFile;
    final nova = AppPalette.of(context);

    return AnimatedSwitcher(
      duration: MotionCurves.standardDuration,
      switchInCurve: MotionCurves.standard,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => SizeTransition(
        sizeFactor: anim,
        alignment: Alignment.topCenter,
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: file == null
          ? const SizedBox.shrink()
          : Padding(
              key: ValueKey(file.fileId),
              padding: margin,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: GlassSurface(
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: nova.isDark ? 0.35 : 0.09),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 10, 6),
                        child: Row(
                          children: [
                            NovaTapButton(
                              onPressed: state.audioLoading ? null : state.toggleAudioPlayPause,
                              padding: const EdgeInsets.all(6),
                              borderRadius: BorderRadius.circular(999),
                              color: nova.accent,
                              child: state.audioLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      state.audioIsPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    file.fileName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: nova.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    '${formatDurationSec(state.audioPosition.inSeconds.toDouble())} / ${formatDurationSec((state.audioDuration.inSeconds > 0 ? state.audioDuration.inSeconds : (file.duration ?? 0)).toDouble())}',
                                    style: TextStyle(
                                      color: nova.textSecondary,
                                      fontSize: 11,
                                      fontFamily: 'Nunito',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            NovaTapButton(
                              onPressed: () {
                                final idx = _speeds.indexWhere((s) => (s - state.audioSpeed).abs() < 0.05);
                                final next = _speeds[(idx + 1) % _speeds.length];
                                state.setAudioSpeed(next);
                              },
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              borderRadius: BorderRadius.circular(999),
                              color: (state.audioSpeed - 1.0).abs() > 0.05
                                  ? nova.accentSoft
                                  : nova.bgTertiary,
                              child: Text(
                                _speedLabel(state.audioSpeed),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: (state.audioSpeed - 1.0).abs() > 0.05
                                      ? nova.accent
                                      : nova.textSecondary,
                                  fontFamily: 'Nunito',
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            NovaTapButton(
                              onPressed: () => state.setAudioLoop(!state.audioLoop),
                              padding: const EdgeInsets.all(6),
                              borderRadius: BorderRadius.circular(999),
                              color: state.audioLoop ? nova.accentSoft : Colors.transparent,
                              child: Icon(
                                Icons.repeat_rounded,
                                size: 17,
                                color: state.audioLoop ? nova.accent : nova.textSecondary,
                              ),
                            ),
                            NovaTapButton(
                              onPressed: () => state.setAudioVolume(state.audioVolume > 0 ? 0.0 : 1.0),
                              padding: const EdgeInsets.all(6),
                              borderRadius: BorderRadius.circular(999),
                              child: Icon(
                                state.audioVolume == 0
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_up_rounded,
                                size: 17,
                                color: state.audioVolume == 0 ? nova.textTertiary : nova.textSecondary,
                              ),
                            ),
                            NovaTapButton(
                              onPressed: state.stopAudio,
                              padding: const EdgeInsets.all(6),
                              borderRadius: BorderRadius.circular(999),
                              child: Icon(Icons.close_rounded, size: 17, color: nova.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2.6,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
                          activeTrackColor: nova.accent,
                          inactiveTrackColor: nova.borderSecondary,
                          thumbColor: nova.accent,
                        ),
                        child: Slider(
                          value: state.audioDuration.inMilliseconds > 0
                              ? state.audioPosition.inMilliseconds
                                  .toDouble()
                                  .clamp(0.0, state.audioDuration.inMilliseconds.toDouble())
                                  .toDouble()
                              : 0.0,
                          min: 0.0,
                          max: state.audioDuration.inMilliseconds > 0
                              ? state.audioDuration.inMilliseconds.toDouble()
                              : 1.0,
                          onChanged: (val) {
                            state.seekAudio(Duration(milliseconds: val.round()));
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
