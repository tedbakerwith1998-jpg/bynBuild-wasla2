import 'package:audioplayers/audioplayers.dart';

import 'store.dart';

class Sfx {
  static bool sound = true;
  static bool music = true;
  static final Map<String, AudioPlayer> _pool = {};
  static AudioPlayer? _bg;

  static void init() {
    sound = Store.getInt('sound', 1) == 1;
    music = Store.getInt('music', 1) == 1;
  }

  static Future<void> play(String name) async {
    if (!sound) return;
    try {
      final p = _pool.putIfAbsent(name, () => AudioPlayer());
      await p.stop();
      await p.play(AssetSource('sounds/$name.wav'), volume: 0.8);
    } catch (_) {}
  }

  static Future<void> startMusic() async {
    if (!music) return;
    try {
      final p = _bg ??= AudioPlayer();
      await p.setReleaseMode(ReleaseMode.loop);
      await p.play(AssetSource('sounds/music.wav'), volume: 0.22);
    } catch (_) {}
  }

  static Future<void> stopMusic() async {
    try {
      await _bg?.stop();
    } catch (_) {}
  }

  static Future<void> pauseMusic() async {
    try {
      await _bg?.pause();
    } catch (_) {}
  }

  static Future<void> resumeMusic() async {
    if (!music) return;
    try {
      if (_bg == null) {
        await startMusic();
      } else if (_bg!.state == PlayerState.paused) {
        await _bg!.resume();
      }
    } catch (_) {}
  }

  static void setSound(bool v) {
    sound = v;
    Store.setInt('sound', v ? 1 : 0);
  }

  static void setMusic(bool v) {
    music = v;
    Store.setInt('music', v ? 1 : 0);
    if (v) {
      startMusic();
    } else {
      stopMusic();
    }
  }
}
