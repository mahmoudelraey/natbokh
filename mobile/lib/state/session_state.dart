import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_client.dart';

/// The logged-in user (mobile number login). Kept on the phone, so the user
/// stays logged in between app launches.
class Session {
  const Session({required this.token, required this.phone, this.name});

  final String token;

  /// E.164, e.g. +201001234567.
  final String phone;
  final String? name;

  /// "+20 100 123 4567" -> shown left-to-right inside Arabic text.
  String get displayPhone => '⁦$phone⁩';
}

class SessionNotifier extends Notifier<Session?> {
  static const _token = 'session_token';
  static const _phone = 'session_phone';
  static const _name = 'session_name';

  @override
  Session? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_token);
    final phone = prefs.getString(_phone);
    if (token != null && phone != null && state == null) {
      state = Session(token: token, phone: phone, name: prefs.getString(_name));
    }
  }

  /// Logs in (or registers on first use) with a mobile number.
  Future<void> login(String phone, {String? name}) async {
    final result = await ref.read(apiClientProvider).login(phone: phone, name: name);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_token, result.token);
    await prefs.setString(_phone, result.phone);
    if (result.name != null) {
      await prefs.setString(_name, result.name!);
    } else {
      await prefs.remove(_name);
    }
    state = Session(token: result.token, phone: result.phone, name: result.name);
  }

  Future<void> logout() async {
    final token = state?.token;
    await _clear();
    if (token != null) await ref.read(apiClientProvider).logout(token);
  }

  /// Deletes the account and its history on the server, then logs out.
  Future<void> deleteAccount() async {
    final token = state?.token;
    if (token != null) await ref.read(apiClientProvider).deleteAccount(token);
    await _clear();
  }

  /// The server no longer knows this login (401): forget it on the phone.
  Future<void> expired() => _clear();

  Future<void> _clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_token);
    await prefs.remove(_phone);
    await prefs.remove(_name);
    state = null;
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, Session?>(SessionNotifier.new);
