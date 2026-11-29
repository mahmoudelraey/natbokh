import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

const _key = 'device_id';
String? _cached;

/// Anonymous id for this install, created on first run. No login, no personal
/// data: it only lets the backend count each phone once when people rate AI dishes.
Future<String> deviceId() async {
  if (_cached != null) return _cached!;
  final prefs = await SharedPreferences.getInstance();
  var id = prefs.getString(_key);
  if (id == null || id.isEmpty) {
    final rnd = Random.secure();
    id = List.generate(16, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    await prefs.setString(_key, id);
  }
  return _cached = id;
}
