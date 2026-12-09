import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Sounds of the cook-mode timer: a tick for each of the last 5 seconds and
/// an alarm that rings when time is up, until it's stopped (or a minute passes).
class TimerSounds {
  TimerSounds()
      : _tick = AudioPlayer(),
        _alarm = AudioPlayer() {
    _tick.setReleaseMode(ReleaseMode.stop);
    _alarm.setReleaseMode(ReleaseMode.loop);
  }

  final AudioPlayer _tick;
  final AudioPlayer _alarm;
  Timer? _autoStop;
  Timer? _buzz;

  /// Rings at most this long if nobody stops it.
  static const maxRing = Duration(minutes: 1);

  bool get ringing => _autoStop?.isActive ?? false;

  /// One countdown beep (last 5 seconds).
  Future<void> tick() async {
    HapticFeedback.selectionClick();
    try {
      await _tick.stop();
      await _tick.play(AssetSource('sounds/tick.wav'), volume: 1);
    } catch (_) {
      // No sound on this device: the vibration and the numbers still show it.
    }
  }

  /// Time's up: loops the alarm and vibrates every second.
  Future<void> ring() async {
    stopRinging();
    _autoStop = Timer(maxRing, stopRinging);
    HapticFeedback.heavyImpact();
    _buzz = Timer.periodic(const Duration(milliseconds: 1100), (_) => HapticFeedback.heavyImpact());
    try {
      await _alarm.play(AssetSource('sounds/alarm.wav'), volume: 1);
    } catch (_) {
      // Ignore: the alarm sheet still shows.
    }
  }

  void stopRinging() {
    _autoStop?.cancel();
    _autoStop = null;
    _buzz?.cancel();
    _buzz = null;
    _alarm.stop().catchError((_) {});
  }

  void dispose() {
    stopRinging();
    _tick.dispose();
    _alarm.dispose();
  }
}
