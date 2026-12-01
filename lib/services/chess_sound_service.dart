import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

enum ChessSoundType {
  moveSelf,
  moveOpponent,
  capture,
  castle,
  moveCheck,
  promote,
  gameStart,
  gameEnd,
  illegal,
}

class ChessSoundService {
  ChessSoundService._();

  static final ChessSoundService instance = ChessSoundService._();

  static const Set<String> validEmotes = {
    'cry',
    'cunning',
    'laugh',
    'mad',
    'nice',
    'trol',
  };

  static const int _sampleRate = 22050;
  static final Map<ChessSoundType, Uint8List> _wavCache = {};
  static final Map<ChessSoundType, String> _wavFilePaths = {};

  bool _audioContextConfigured = false;
  bool moveSoundMuted = false;
  bool emoteSoundMuted = false;

  static ChessSoundType soundForMove({
    bool capture = false,
    bool castle = false,
    bool promotion = false,
    bool check = false,
    required bool mine,
  }) {
    if (check) return ChessSoundType.moveCheck;
    if (promotion) return ChessSoundType.promote;
    if (castle) return ChessSoundType.castle;
    if (capture) return ChessSoundType.capture;
    return mine ? ChessSoundType.moveSelf : ChessSoundType.moveOpponent;
  }

  static Uint8List buildWavBytes(ChessSoundType type) {
    return _wavCache.putIfAbsent(type, () => _synthesizeWav(type));
  }

  Future<void> _ensureAudioContext() async {
    if (_audioContextConfigured) return;
    _audioContextConfigured = true;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.ambient,
            options: const {AVAudioSessionOptions.mixWithOthers},
          ),
        ),
      );
    } catch (_) {}
  }

  Future<String?> _ensureWavFile(ChessSoundType type) async {
    final existing = _wavFilePaths[type];
    if (existing != null && File(existing).existsSync()) return existing;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/chess_snd_${type.name}.wav');
      if (!file.existsSync()) {
        await file.writeAsBytes(buildWavBytes(type), flush: true);
      }
      _wavFilePaths[type] = file.path;
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> _playOneShot(Source source, {required double volume}) async {
    await _ensureAudioContext();
    final player = AudioPlayer();
    var disposed = false;
    StreamSubscription<void>? sub;
    Timer? guard;

    void cleanup() {
      if (disposed) return;
      disposed = true;
      guard?.cancel();
      unawaited(sub?.cancel());
      unawaited(player.dispose());
    }

    sub = player.onPlayerComplete.listen((_) => cleanup());
    guard = Timer(const Duration(seconds: 4), cleanup);

    try {
      await player.setReleaseMode(ReleaseMode.stop);
      await player.play(source, volume: volume);
    } catch (_) {
      cleanup();
    }
  }

  Future<void> playMoveSound(ChessSoundType type) async {
    if (moveSoundMuted) return;
    try {
      final path = await _ensureWavFile(type);
      final Source source = path != null
          ? DeviceFileSource(path)
          : BytesSource(buildWavBytes(type));
      await _playOneShot(source, volume: 0.85);
    } catch (_) {}
  }

  Future<void> playEmoteSound(String emote) async {
    if (emoteSoundMuted || !validEmotes.contains(emote)) return;
    try {
      await _playOneShot(AssetSource('sounds/chess/$emote.ogg'), volume: 0.9);
    } catch (_) {}
  }

  static Uint8List _synthesizeWav(ChessSoundType type) {
    final double durationSec;
    switch (type) {
      case ChessSoundType.moveSelf:
      case ChessSoundType.moveOpponent:
        durationSec = 0.09;
      case ChessSoundType.capture:
        durationSec = 0.14;
      case ChessSoundType.castle:
        durationSec = 0.20;
      case ChessSoundType.moveCheck:
        durationSec = 0.36;
      case ChessSoundType.promote:
        durationSec = 0.48;
      case ChessSoundType.gameStart:
        durationSec = 0.55;
      case ChessSoundType.gameEnd:
        durationSec = 0.85;
      case ChessSoundType.illegal:
        durationSec = 0.18;
    }

    final totalSamples = (_sampleRate * durationSec).round();
    final samples = Float64List(totalSamples);

    switch (type) {
      case ChessSoundType.moveSelf:
        _mixWoodTap(samples, 0.0, 520, 0.80, 1.0);
      case ChessSoundType.moveOpponent:
        _mixWoodTap(samples, 0.0, 470, 0.75, 1.0);
      case ChessSoundType.capture:
        _mixWoodTap(samples, 0.0, 430, 0.85, 1.2);
        _mixWoodTap(samples, 0.028, 610, 0.65, 1.0);
      case ChessSoundType.castle:
        _mixWoodTap(samples, 0.0, 520, 0.75, 1.0);
        _mixWoodTap(samples, 0.11, 470, 0.80, 1.0);
      case ChessSoundType.moveCheck:
        _mixWoodTap(samples, 0.0, 500, 0.80, 1.0);
        _mixChime(samples, 0.02, 1046, 0.32, 0.26);
      case ChessSoundType.promote:
        _mixWoodTap(samples, 0.0, 520, 0.75, 1.0);
        _mixChime(samples, 0.05, 784, 0.24, 0.22);
        _mixChime(samples, 0.13, 1175, 0.32, 0.22);
      case ChessSoundType.gameStart:
        _mixChime(samples, 0.0, 659, 0.32, 0.25);
        _mixChime(samples, 0.11, 988, 0.42, 0.25);
      case ChessSoundType.gameEnd:
        _mixChime(samples, 0.0, 988, 0.30, 0.24);
        _mixChime(samples, 0.12, 784, 0.30, 0.24);
        _mixChime(samples, 0.24, 523, 0.56, 0.24);
      case ChessSoundType.illegal:
        _mixWoodTap(samples, 0.0, 300, 0.65, 0.8);
        _mixWoodTap(samples, 0.08, 300, 0.65, 0.8);
    }

    return _encodePcm16Wav(samples);
  }

  static void _mixWoodTap(
    Float64List out,
    double startSec,
    double pitchHz,
    double level,
    double decayScale,
  ) {
    final startIdx = (startSec * _sampleRate).round();
    final rng = math.Random(pitchHz.round() + startIdx);
    final len = (0.08 * decayScale * _sampleRate).round();
    for (var i = 0; i < len && startIdx + i < out.length; i++) {
      final t = i / _sampleRate;
      final env = math.exp(-t / (0.016 * decayScale));
      final body = math.sin(2 * math.pi * (pitchHz * 0.42) * t * math.exp(-t * 6)) * 0.55;
      final click = math.sin(2 * math.pi * pitchHz * t) * 0.30;
      final noise = (rng.nextDouble() * 2 - 1) * math.exp(-t / 0.008) * 0.35;
      out[startIdx + i] += (body + click + noise) * env * level;
    }
  }

  static void _mixChime(
    Float64List out,
    double startSec,
    double freqHz,
    double durSec,
    double level,
  ) {
    final startIdx = (startSec * _sampleRate).round();
    final len = (durSec * _sampleRate).round();
    for (var i = 0; i < len && startIdx + i < out.length; i++) {
      final t = i / _sampleRate;
      final attack = (t / 0.008).clamp(0.0, 1.0);
      final env = attack * math.exp(-t / (durSec * 0.35));
      final h1 = math.sin(2 * math.pi * freqHz * t);
      final h2 = math.sin(2 * math.pi * (freqHz * 2.01) * t) * 0.33;
      final h3 = math.sin(2 * math.pi * (freqHz * 3.98) * t) * 0.18;
      out[startIdx + i] += (h1 + h2 + h3) * env * level;
    }
  }

  static Uint8List _encodePcm16Wav(Float64List samples) {
    final dataLen = samples.length * 2;
    final buffer = ByteData(44 + dataLen);

    void writeAscii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        buffer.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    buffer.setUint32(4, 36 + dataLen, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little);
    buffer.setUint16(20, 1, Endian.little);
    buffer.setUint16(22, 1, Endian.little);
    buffer.setUint32(24, _sampleRate, Endian.little);
    buffer.setUint32(28, _sampleRate * 2, Endian.little);
    buffer.setUint16(32, 2, Endian.little);
    buffer.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    buffer.setUint32(40, dataLen, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      final clamped = samples[i].clamp(-0.98, 0.98);
      buffer.setInt16(44 + i * 2, (clamped * 32767).round(), Endian.little);
    }

    return buffer.buffer.asUint8List();
  }
}
