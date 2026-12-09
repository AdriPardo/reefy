import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';

/// Cues the shell can ask for. Music is a separate bus.
enum AudioCue {
  correct,
  wrong,
  combo,
  button,
  reward,
  gameOver,
  perfect,
  bomb,
  unlock,
  levelUp,
  fever,
}

/// Playback port. Tests use a recorder. Devices use [AssetAudioOutput].
abstract interface class AudioOutput {
  /// Plays [cue]. [rate] above 1 raises the pitch (used for combo streaks).
  Future<void> playEffect(AudioCue cue, double volume, {double rate = 1});

  Future<void> setMusicVolume(double volume);
}

class NullAudioOutput implements AudioOutput {
  const NullAudioOutput();

  @override
  Future<void> playEffect(
    AudioCue cue,
    double volume, {
    double rate = 1,
  }) async {}

  @override
  Future<void> setMusicVolume(double volume) async {}
}

class RecordingAudioOutput implements AudioOutput {
  final List<AudioCue> effects = <AudioCue>[];
  final List<double> effectVolumes = <double>[];
  final List<double> musicVolumes = <double>[];
  final List<double> rates = <double>[];

  @override
  Future<void> playEffect(
    AudioCue cue,
    double volume, {
    double rate = 1,
  }) async {
    effects.add(cue);
    effectVolumes.add(volume);
    rates.add(rate);
  }

  @override
  Future<void> setMusicVolume(double volume) async {
    musicVolumes.add(volume);
  }
}

/// Original tones in `assets/audio`. A missing backend disables playback
/// instead of throwing into the round.
///
/// Effects rotate through a small pool of players so fast play does not cut
/// the previous sound off.
class AssetAudioOutput implements AudioOutput {
  static const int _poolSize = 5;

  AudioPlayer? _music;
  final List<AudioPlayer> _pool = <AudioPlayer>[];
  int _next = 0;
  bool _disabled = false;

  @override
  Future<void> playEffect(
    AudioCue cue,
    double volume, {
    double rate = 1,
  }) async {
    if (_disabled || volume <= 0) {
      return;
    }
    try {
      if (_pool.length < _poolSize) {
        final AudioPlayer created = AudioPlayer();
        await created.setPlayerMode(PlayerMode.lowLatency);
        _pool.add(created);
      }
      final AudioPlayer player = _pool[_next % _pool.length];
      _next += 1;
      await player.stop();
      await player.setVolume(volume);
      if (rate != 1) {
        await player.setPlaybackRate(rate);
      } else {
        await player.setPlaybackRate(1);
      }
      await player.play(AssetSource('audio/${_file(cue)}.wav'));
    } on Object {
      _disabled = true;
    }
  }

  @override
  Future<void> setMusicVolume(double volume) async {
    if (_disabled) {
      return;
    }
    try {
      final AudioPlayer player = _music ??= AudioPlayer();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(volume);
      if (volume <= 0) {
        await player.stop();
        return;
      }
      if (player.state != PlayerState.playing) {
        await player.play(AssetSource('audio/music.wav'));
      }
    } on Object {
      _disabled = true;
    }
  }

  String _file(AudioCue cue) {
    return switch (cue) {
      AudioCue.correct => 'correct',
      AudioCue.wrong => 'wrong',
      AudioCue.combo => 'combo',
      AudioCue.button => 'button',
      AudioCue.reward => 'reward',
      AudioCue.gameOver => 'game_over',
      AudioCue.perfect => 'perfect',
      AudioCue.bomb => 'bomb',
      AudioCue.unlock => 'unlock',
      AudioCue.levelUp => 'level_up',
      AudioCue.fever => 'fever',
    };
  }
}

AudioOutput createAudioOutput() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) {
    return const NullAudioOutput();
  }
  return AssetAudioOutput();
}

/// Two volume buses. Effects never change the music player, and music never
/// plays an effect cue.
class AudioDirector {
  AudioDirector({AudioOutput? output, double music = 0.7, double effects = 1})
    : output = output ?? createAudioOutput(),
      musicVolume = music.clamp(0, 1).toDouble(),
      effectsVolume = effects.clamp(0, 1).toDouble();

  final AudioOutput output;
  double musicVolume;
  double effectsVolume;

  /// Plays [cue]. A [rate] above 1 raises the pitch.
  void play(AudioCue cue, {double rate = 1}) {
    if (effectsVolume <= 0) {
      return;
    }
    unawaited(_play(cue, rate));
  }

  Future<void> _play(AudioCue cue, double rate) async {
    try {
      await output.playEffect(cue, effectsVolume, rate: rate);
    } on Object {
      // The round must not fail because a speaker is missing.
    }
  }

  void setMusicVolume(double value) {
    musicVolume = value.clamp(0, 1).toDouble();
    unawaited(_pushMusic());
  }

  Future<void> _pushMusic() async {
    try {
      await output.setMusicVolume(musicVolume);
    } on Object {
      // Ignore a missing music backend.
    }
  }

  void setEffectsVolume(double value) {
    effectsVolume = value.clamp(0, 1).toDouble();
  }

  void applySaved({required double music, required double effects}) {
    setEffectsVolume(effects);
    setMusicVolume(music);
  }
}
