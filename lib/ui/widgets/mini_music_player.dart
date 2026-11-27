import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import 'nova_tap_button.dart';
import 'screen_transition.dart';
import 'telegram_icons.dart';

class MiniMusicPlayer extends StatelessWidget {
  final EdgeInsetsGeometry margin;

  const MiniMusicPlayer({
    super.key,
    this.margin = const EdgeInsets.fromLTRB(10, 4, 10, 4),
  });

  static const List<double> _speeds = [0.5, 0.75, 1.0, 1.5, 2.0];

  String _speedLabel(double speed) {
    if ((speed - 1.0).abs() < 0.01) return '1x';
    if ((speed - 0.75).abs() < 0.01) return '0.75x';
    if ((speed - 0.5).abs() < 0.01) return '0.5x';
    if ((speed - 1.5).abs() < 0.01) return '1.5x';
    return '2x';
  }

  Uint8List? _decodeCover(FileMetadata file) {
    final raw = file.audioCover;
    if (raw == null || !raw.startsWith('data:image/')) return null;
    final comma = raw.indexOf(',');
    if (comma <= 0) return null;
    try {
      return base64Decode(raw.substring(comma + 1));
    } catch (_) {
      return null;
    }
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
                textDirection: TextDirection.ltr,
                child: TelegramHeaderGlassBox(
                  height: 48,
                  borderRadius: BorderRadius.circular(18),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 0, 6, 3),
                            child: Row(
                              children: [
                                Builder(
                                  builder: (context) {
                                    final cover = _decodeCover(file);
                                    return Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: nova.accentSoft,
                                        shape: BoxShape.circle,
                                      ),
                                      child: cover != null
                                          ? ClipOval(
                                              child: Image.memory(
                                                cover,
                                                width: 30,
                                                height: 30,
                                                fit: BoxFit.cover,
                                              ),
                                            )
                                          : Center(
                                              child: TgMusicGlyphIcon(
                                                size: 16,
                                                color: nova.accent,
                                              ),
                                            ),
                                    );
                                  },
                                ),
                                const SizedBox(width: 6),
                                NovaTapButton(
                                  onPressed:
                                      state.audioLoading ? null : state.toggleAudioPlayPause,
                                  padding: const EdgeInsets.all(6),
                                  borderRadius: BorderRadius.circular(999),
                                  child: state.audioLoading
                                      ? SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: nova.accent,
                                          ),
                                        )
                                      : (state.audioIsPlaying
                                          ? TgPauseFilledIcon(size: 20, color: nova.accent)
                                          : TgPlayFilledIcon(size: 20, color: nova.accent)),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (file.title != null && file.title!.trim().isNotEmpty)
                                            ? file.title!.trim()
                                            : file.fileName.replaceFirst(RegExp(r'\.[^/.]+$'), ''),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textDirection: isLtrText(file.title ?? file.fileName)
                                            ? TextDirection.ltr
                                            : TextDirection.rtl,
                                        style: TextStyle(
                                          color: nova.textPrimary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          height: 1.15,
                                        ),
                                      ),
                                      Text(
                                        '${formatDurationSec(state.audioPosition.inSeconds.toDouble())} / ${formatDurationSec((state.audioDuration.inSeconds > 0 ? state.audioDuration.inSeconds : (file.duration ?? 0)).toDouble())}${(file.artist != null && file.artist!.trim().isNotEmpty) ? ' • ${file.artist!.trim()}' : ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: nova.textSecondary,
                                          fontSize: 11,
                                          height: 1.15,
                                          fontFamily: 'Nunito',
                                          fontFamilyFallback: const ['Vazir', 'sans-serif'],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                NovaTapButton(
                                  onPressed: () {
                                    final idx = _speeds.indexWhere(
                                        (s) => (s - state.audioSpeed).abs() < 0.05);
                                    final next = _speeds[(idx + 1) % _speeds.length];
                                    state.setAudioSpeed(next);
                                  },
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  borderRadius: BorderRadius.circular(999),
                                  color: (state.audioSpeed - 1.0).abs() > 0.05
                                      ? nova.accentSoft
                                      : Colors.transparent,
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
                                NovaTapButton(
                                  onPressed: () => state.setAudioLoop(!state.audioLoop),
                                  padding: const EdgeInsets.all(6),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Icon(
                                    Icons.repeat_rounded,
                                    size: 17,
                                    color: state.audioLoop ? nova.accent : nova.textSecondary,
                                  ),
                                ),
                                NovaTapButton(
                                  onPressed: () =>
                                      state.setAudioVolume(state.audioVolume > 0 ? 0.0 : 1.0),
                                  padding: const EdgeInsets.all(6),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Icon(
                                    state.audioVolume == 0
                                        ? Icons.volume_off_rounded
                                        : Icons.volume_up_rounded,
                                    size: 17,
                                    color: state.audioVolume == 0
                                        ? nova.textTertiary
                                        : nova.textSecondary,
                                  ),
                                ),
                                NovaTapButton(
                                  onPressed: state.stopAudio,
                                  padding: const EdgeInsets.all(4),
                                  borderRadius: BorderRadius.circular(999),
                                  child: TgCloseIcon(size: 24, color: nova.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _HairlineSeekBar(
                            positionMs: state.audioPosition.inMilliseconds.toDouble(),
                            durationMs: (state.audioDuration.inMilliseconds > 0
                                    ? state.audioDuration.inMilliseconds
                                    : ((file.duration ?? 0) * 1000).round())
                                .toDouble(),
                            activeColor: nova.accent,
                            trackColor: nova.borderSecondary.withValues(alpha: 0.45),
                            onSeek: (ms) => state.seekAudio(Duration(milliseconds: ms.round())),
                          ),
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

class _HairlineSeekBar extends StatelessWidget {
  final double positionMs;
  final double durationMs;
  final Color activeColor;
  final Color trackColor;
  final ValueChanged<double> onSeek;

  const _HairlineSeekBar({
    required this.positionMs,
    required this.durationMs,
    required this.activeColor,
    required this.trackColor,
    required this.onSeek,
  });

  @override
  Widget build(BuildContext context) {
    final safeDur = durationMs > 0 ? durationMs : 1.0;
    final ratio = (positionMs / safeDur).clamp(0.0, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (details) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null || box.size.width <= 0) return;
        final r = (details.localPosition.dx / box.size.width).clamp(0.0, 1.0);
        onSeek(r * safeDur);
      },
      onTapDown: (details) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null || box.size.width <= 0) return;
        final r = (details.localPosition.dx / box.size.width).clamp(0.0, 1.0);
        onSeek(r * safeDur);
      },
      child: SizedBox(
        height: 10,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: 2.8,
            width: double.infinity,
            child: Stack(
              children: [
                Container(color: trackColor),
                FractionallySizedBox(
                  widthFactor: ratio,
                  child: Container(color: activeColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
