import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/services.dart';

import '../models/belt_and_meta.dart';

/// Bundled offline sound effects synthesized into `assets/audio/*.wav`.
enum GameSfx {
  kickLight('kick_light.wav', 0.65),
  kickHeavy('kick_heavy.wav', 0.80),
  dash('dash.wav', 0.60),
  specialTornado('special_tornado.wav', 0.85),
  kiCast('ki_cast.wav', 0.72),
  hitPlayer('hit_player.wav', 0.80),
  enemyDie('enemy_die.wav', 0.70),
  wallSlam('wall_slam.wav', 0.82),
  perfectDodge('perfect_dodge.wav', 0.85),
  roomClear('room_clear.wav', 0.85),
  boonPick('boon_pick.wav', 0.80),
  bossPhase('boss_phase.wav', 0.90);

  const GameSfx(this.fileName, this.volume);

  final String fileName;
  final double volume;
}

/// Tactile Android haptic feedback levels aligned with impact intensity.
enum HapticKind { light, medium, heavy, selection }

/// Offline retro WAV audio & native Android haptics service obeying
/// [MetaProgress] toggles and safely no-oping when [testMode] is true.
class AudioService {
  AudioService({
    MetaProgress? meta,
    this.testMode = false,
  })  : _sfxEnabled = meta?.sfxEnabled ?? true,
        _musicEnabled = meta?.musicEnabled ?? true,
        _hapticsEnabled = meta?.hapticsEnabled ?? true;

  static const String bgmFileName = 'bgm_korea.wav';
  static const double bgmVolume = 0.40;

  final bool testMode;

  bool _sfxEnabled;
  bool _musicEnabled;
  bool _hapticsEnabled;
  bool _bgmPlaying = false;
  bool _bgmWanted = false;
  bool _initialized = false;

  bool get sfxEnabled => _sfxEnabled;
  bool get musicEnabled => _musicEnabled;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get bgmPlaying => _bgmPlaying;

  /// Preloads all bundled SFX and background music into memory for zero-lag
  /// playback. Safe no-op in headless tests or unsupported environments.
  Future<void> init() async {
    if (_initialized || testMode) return;
    _initialized = true;
    try {
      await FlameAudio.bgm.initialize();
      await FlameAudio.audioCache.loadAll([
        bgmFileName,
        for (final sfx in GameSfx.values) sfx.fileName,
      ]);
    } catch (_) {
      // Missing audio backend in CI/headless devices must never break gameplay.
    }
  }

  /// Synchronizes audio/haptic toggles with updated [MetaProgress] settings.
  void updateMeta(MetaProgress meta) {
    _sfxEnabled = meta.sfxEnabled;
    _hapticsEnabled = meta.hapticsEnabled;
    final musicChanged = _musicEnabled != meta.musicEnabled;
    _musicEnabled = meta.musicEnabled;

    if (!musicChanged) return;
    if (!_musicEnabled) {
      _stopBgmInternal();
    } else if (_bgmWanted) {
      startBgm();
    }
  }

  /// Plays a bundled SFX clip when enabled and not in [testMode].
  void playSfx(GameSfx sfx) {
    if (testMode || !_sfxEnabled) return;
    try {
      FlameAudio.play(sfx.fileName, volume: sfx.volume);
    } catch (_) {
      // Swallow platform audio errors gracefully.
    }
  }

  /// Starts the looping Korean pentatonic chiptune BGM when enabled.
  void startBgm() {
    _bgmWanted = true;
    if (testMode || !_musicEnabled || _bgmPlaying) return;
    try {
      FlameAudio.bgm.play(bgmFileName, volume: bgmVolume);
      _bgmPlaying = true;
    } catch (_) {
      _bgmPlaying = false;
    }
  }

  /// Stops background music playback and clears the desired-playing flag.
  void stopBgm() {
    _bgmWanted = false;
    _stopBgmInternal();
  }

  /// Temporarily pauses background music (e.g., app backgrounded or pause menu).
  void pauseBgm() {
    if (testMode || !_bgmPlaying) return;
    try {
      FlameAudio.bgm.pause();
    } catch (_) {
      // Ignore unsupported audio pause calls.
    }
  }

  /// Resumes background music if it was started and music remains enabled.
  void resumeBgm() {
    if (testMode || !_musicEnabled || !_bgmWanted) return;
    if (!_bgmPlaying) {
      startBgm();
      return;
    }
    try {
      FlameAudio.bgm.resume();
    } catch (_) {
      // Ignore unsupported audio resume calls.
    }
  }

  /// Triggers a subtle native Android haptic pulse when enabled.
  void triggerHaptic(HapticKind kind) {
    if (testMode || !_hapticsEnabled) return;
    try {
      switch (kind) {
        case HapticKind.light:
          HapticFeedback.lightImpact();
        case HapticKind.medium:
          HapticFeedback.mediumImpact();
        case HapticKind.heavy:
          HapticFeedback.heavyImpact();
        case HapticKind.selection:
          HapticFeedback.selectionClick();
      }
    } catch (_) {
      // Ignore missing platform haptic channel.
    }
  }

  /// Stops active BGM without permanently disposing the global FlameAudio player.
  void dispose() {
    stopBgm();
  }

  void _stopBgmInternal() {
    if (!_bgmPlaying) return;
    _bgmPlaying = false;
    if (testMode) return;
    try {
      FlameAudio.bgm.stop();
    } catch (_) {
      // Ignore stop failures during teardown.
    }
  }
}
