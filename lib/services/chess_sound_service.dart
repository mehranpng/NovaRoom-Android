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

  static const int _sampleRate = 44100;
  static final Float64List _noiseBuffer = _buildNoiseBuffer();
  static final Map<ChessSoundType, Uint8List> _wavCache = {};
  static final Map<ChessSoundType, String> _wavFilePaths = {};

  static final AudioContext _gameAudioContext = AudioContext(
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
  );

  final Map<ChessSoundType, AudioPlayer> _sfxPlayers = {};
  AudioPlayer? _emotePlayer;
  bool _audioContextConfigured = false;
  Future<void>? _preloadFuture;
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
      await AudioPlayer.global.setAudioContext(_gameAudioContext);
    } catch (_) {}
  }

  Future<String?> _ensureWavFile(ChessSoundType type) async {
    final existing = _wavFilePaths[type];
    if (existing != null && File(existing).existsSync()) return existing;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/chess_snd_v2_${type.name}.wav');
      if (!file.existsSync()) {
        await file.writeAsBytes(buildWavBytes(type), flush: true);
      }
      _wavFilePaths[type] = file.path;
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<AudioPlayer> _ensureSfxPlayer(ChessSoundType type, String path) async {
    final existing = _sfxPlayers[type];
    if (existing != null) return existing;
    final player = AudioPlayer();
    _sfxPlayers[type] = player;
    try {
      await player.setAudioContext(_gameAudioContext);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setPlayerMode(PlayerMode.lowLatency);
      await player.setSource(DeviceFileSource(path));
    } catch (_) {
      try {
        await player.setPlayerMode(PlayerMode.mediaPlayer);
        await player.setSource(DeviceFileSource(path));
      } catch (_) {}
    }
    return player;
  }

  Future<void> preload() {
    return _preloadFuture ??= _doPreload();
  }

  Future<void> _doPreload() async {
    await _ensureAudioContext();
    for (final type in ChessSoundType.values) {
      final path = await _ensureWavFile(type);
      if (path != null) {
        await _ensureSfxPlayer(type, path);
      }
    }
  }

  Future<void> playMoveSound(ChessSoundType type) async {
    if (moveSoundMuted) return;
    try {
      await _ensureAudioContext();
      final path = await _ensureWavFile(type);
      if (path != null) {
        final player = await _ensureSfxPlayer(type, path);
        try {
          await player.stop();
          await player.play(DeviceFileSource(path), volume: 0.95);
          return;
        } catch (_) {
          await player.setPlayerMode(PlayerMode.mediaPlayer);
          await player.stop();
          await player.play(DeviceFileSource(path), volume: 0.95);
          return;
        }
      }
      await _playFallbackOneShot(BytesSource(buildWavBytes(type)), volume: 0.95);
    } catch (_) {}
  }

  Future<void> playEmoteSound(String emote) async {
    if (emoteSoundMuted || !validEmotes.contains(emote)) return;
    try {
      await _ensureAudioContext();
      var player = _emotePlayer;
      if (player == null) {
        player = AudioPlayer();
        _emotePlayer = player;
        await player.setAudioContext(_gameAudioContext);
        await player.setReleaseMode(ReleaseMode.stop);
      }
      await player.stop();
      await player.play(AssetSource('sounds/chess/$emote.ogg'), volume: 0.9);
    } catch (_) {}
  }

  Future<void> _playFallbackOneShot(Source source, {required double volume}) async {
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
      await player.setAudioContext(_gameAudioContext);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.play(source, volume: volume);
    } catch (_) {
      cleanup();
    }
  }

  static Float64List _buildNoiseBuffer() {
    final len = (_sampleRate * 0.2).floor();
    final data = Float64List(len);
    final rng = math.Random(1337);
    for (var i = 0; i < len; i++) {
      data[i] = (rng.nextDouble() * 2 - 1) * math.pow(1.0 - i / len, 6);
    }
    return data;
  }

  static Uint8List _synthesizeWav(ChessSoundType type) {
    final double durationSec;
    switch (type) {
      case ChessSoundType.moveSelf:
      case ChessSoundType.moveOpponent:
        durationSec = 0.26;
      case ChessSoundType.capture:
        durationSec = 0.30;
      case ChessSoundType.castle:
        durationSec = 0.36;
      case ChessSoundType.moveCheck:
        durationSec = 0.48;
      case ChessSoundType.promote:
        durationSec = 0.62;
      case ChessSoundType.gameStart:
        durationSec = 0.80;
      case ChessSoundType.gameEnd:
        durationSec = 1.12;
      case ChessSoundType.illegal:
        durationSec = 0.34;
    }

    final totalSamples = (_sampleRate * durationSec).round();
    final samples = Float64List(totalSamples);

    switch (type) {
      case ChessSoundType.moveSelf:
        _mixWood(samples, 0.0, 520, 0.8);
      case ChessSoundType.moveOpponent:
        _mixWood(samples, 0.0, 470, 0.75);
      case ChessSoundType.capture:
        _mixWood(samples, 0.0, 430, 0.9, decay: 1.2);
        _mixWood(samples, 0.028, 610, 0.65);
      case ChessSoundType.castle:
        _mixWood(samples, 0.0, 520, 0.75);
        _mixWood(samples, 0.11, 470, 0.8);
      case ChessSoundType.moveCheck:
        _mixWood(samples, 0.0, 500, 0.8);
        _mixChime(samples, 0.02, 1046, 0.35, 0.12);
      case ChessSoundType.promote:
        _mixWood(samples, 0.0, 520, 0.75);
        _mixChime(samples, 0.05, 784, 0.25, 0.1);
        _mixChime(samples, 0.13, 1175, 0.4, 0.1);
      case ChessSoundType.gameStart:
        _mixChime(samples, 0.0, 659, 0.35, 0.13);
        _mixChime(samples, 0.11, 988, 0.6, 0.13);
      case ChessSoundType.gameEnd:
        _mixChime(samples, 0.0, 988, 0.35, 0.13);
        _mixChime(samples, 0.12, 784, 0.35, 0.13);
        _mixChime(samples, 0.24, 523, 0.8, 0.13);
      case ChessSoundType.illegal:
        _mixWood(samples, 0.0, 300, 0.6, decay: 0.8);
        _mixWood(samples, 0.08, 300, 0.6, decay: 0.8);
    }

    _applyMasterAndCompressor(samples);
    return _encodePcm16Wav(samples);
  }

  static void _mixWood(
    Float64List out,
    double startSec,
    double pitch,
    double level, {
    double decay = 1.0,
  }) {
    final startIdx = (startSec * _sampleRate).round();
    final noiseLen = _noiseBuffer.length;
    const bands = <(double, double, double, double)>[
      (1.0, 18.0, 0.07, 1.0),
      (2.32, 22.0, 0.045, 0.55),
      (4.1, 26.0, 0.025, 0.3),
    ];

    final bandOut = Float64List(noiseLen);
    for (final (ratio, q, dur, gain) in bands) {
      final freq = pitch * ratio;
      final w0 = 2.0 * math.pi * freq / _sampleRate;
      final alpha = math.sin(w0) / (2.0 * q);
      final a0 = 1.0 + alpha;
      final b0 = alpha / a0;
      final b2 = -alpha / a0;
      final a1 = (-2.0 * math.cos(w0)) / a0;
      final a2 = (1.0 - alpha) / a0;

      var x1 = 0.0;
      var x2 = 0.0;
      var y1 = 0.0;
      var y2 = 0.0;

      final startGain = gain * 9.0;
      final rampDur = dur * decay;

      for (var i = 0; i < noiseLen; i++) {
        final x0 = _noiseBuffer[i];
        final y0 = b0 * x0 + b2 * x2 - a1 * y1 - a2 * y2;
        x2 = x1;
        x1 = x0;
        y2 = y1;
        y1 = y0;

        final t = i / _sampleRate;
        final env = t <= rampDur
            ? startGain * math.pow(0.0001 / startGain, t / rampDur)
            : 0.0001;
        bandOut[i] += y0 * env;
      }
    }

    final thumpLen = (_sampleRate * 0.1).round();
    final thumpDur = 0.06 * decay;
    final fStart = pitch * 0.42;
    final fEnd = pitch * 0.25;
    var phase = 0.0;

    final maxLen = math.max(noiseLen, thumpLen);
    for (var i = 0; i < maxLen && startIdx + i < out.length; i++) {
      var sample = i < noiseLen ? bandOut[i] : 0.0;
      if (i < thumpLen) {
        final t = i / _sampleRate;
        final freq = t < 0.05
            ? fStart * math.pow(fEnd / fStart, t / 0.05)
            : fEnd;
        phase += 2.0 * math.pi * freq / _sampleRate;
        final tEnv = t <= thumpDur
            ? 0.5 * math.pow(0.0001 / 0.5, t / thumpDur)
            : 0.0001;
        sample += math.sin(phase) * tEnv;
      }
      out[startIdx + i] += sample * level;
    }
  }

  static void _mixChime(
    Float64List out,
    double startSec,
    double freq,
    double dur,
    double level,
  ) {
    final startIdx = (startSec * _sampleRate).round();
    final totalLen = ((dur + 0.05) * _sampleRate).round();
    const harmonics = <double>[1.0, 2.01, 3.98];

    for (var hi = 0; hi < harmonics.length; hi++) {
      final hFreq = freq * harmonics[hi];
      final peak = level / (hi * 2 + 1);
      final decayEnd = dur / (hi + 1);
      for (var i = 0; i < totalLen && startIdx + i < out.length; i++) {
        final t = i / _sampleRate;
        final double env;
        if (t < 0.008) {
          env = 0.0001 + (peak - 0.0001) * (t / 0.008);
        } else if (t <= decayEnd) {
          env = peak * math.pow(0.0001 / peak, (t - 0.008) / (decayEnd - 0.008));
        } else {
          env = 0.0;
        }
        out[startIdx + i] += math.sin(2.0 * math.pi * hFreq * t) * env;
      }
    }
  }

  static void _applyMasterAndCompressor(Float64List samples) {
    const masterGain = 0.9;
    const thresholdDb = -12.0;
    const ratio = 4.0;
    final attackCoeff = math.exp(-1.0 / (0.003 * _sampleRate));
    final releaseCoeff = math.exp(-1.0 / (0.15 * _sampleRate));
    var env = 0.0;

    for (var i = 0; i < samples.length; i++) {
      final x = samples[i] * masterGain;
      final absX = x.abs();
      if (absX > env) {
        env = attackCoeff * env + (1.0 - attackCoeff) * absX;
      } else {
        env = releaseCoeff * env + (1.0 - releaseCoeff) * absX;
      }
      if (env > 1e-6) {
        final envDb = 20.0 * (math.log(env) / math.ln10);
        if (envDb > thresholdDb) {
          final over = envDb - thresholdDb;
          final targetDb = thresholdDb + over / ratio;
          final gainDb = targetDb - envDb;
          final gain = math.pow(10.0, gainDb / 20.0);
          samples[i] = x * gain;
        } else {
          samples[i] = x;
        }
      } else {
        samples[i] = x;
      }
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
