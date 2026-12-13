import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_client.dart';
import '../services/google_auth.dart';

/// The logged-in user ("Sign in with Google"). Kept on the phone, so the user
/// stays logged in between app launches.
class Session {
  const Session({required this.token, this.phone, this.name, this.email, this.photoUrl});

  final String token;

  /// Only on accounts from the old mobile-number login (E.164, e.g. +201001234567).
  final String? phone;
  final String? name;
  final String? email;
  final String? photoUrl;

  /// An account from the old mobile-number login that hasn't moved to Google yet.
  bool get needsGoogle => email == null;

  /// The email, or the old phone number shown left-to-right inside Arabic text.
  String get contact => email ?? (phone == null ? '' : '\u2066$phone\u2069');
}

class SessionNotifier extends Notifier<Session?> {
  static const _token = 'session_token';
  static const _phone = 'session_phone';
  static const _name = 'session_name';
  static const _email = 'session_email';
  static const _photo = 'session_photo';

  @override
  Session? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_token);
    final phone = prefs.getString(_phone);
    final email = prefs.getString(_email);
    if (token != null && (phone != null || email != null) && state == null) {
      state = Session(
        token: token,
        phone: phone,
        name: prefs.getString(_name),
        email: email,
        photoUrl: prefs.getString(_photo),
      );
    }
  }

  /// Google's account picker, then our server. The first login creates the account;
  /// an old mobile-number login on this phone moves to Google with its history.
  /// False when the user closed the picker.
  Future<bool> loginWithGoogle() async {
    final idToken = await GoogleAuth.idToken();
    if (idToken == null) return false;
    final result = await ref.read(apiClientProvider).loginWithGoogle(idToken, currentToken: state?.token);
    final prefs = await SharedPreferences.getInstance();
    Future<void> put(String key, String? value) =>
        value == null ? prefs.remove(key) : prefs.setString(key, value);
    await prefs.setString(_token, result.token);
    await put(_phone, result.phone);
    await put(_name, result.name);
    await put(_email, result.email);
    await put(_photo, result.photoUrl);
    state = Session(
      token: result.token,
      phone: result.phone,
      name: result.name,
      email: result.email,
      photoUrl: result.photoUrl,
    );
    return true;
  }

  Future<void> logout() async {
    final token = state?.token;
    await _clear();
    if (token != null) await ref.read(apiClientProvider).logout(token);
    await GoogleAuth.signOut();
  }

  /// Deletes the account and its history on the server, then logs out.
  Future<void> deleteAccount() async {
    final token = state?.token;
    if (token != null) await ref.read(apiClientProvider).deleteAccount(token);
    await _clear();
    await GoogleAuth.signOut();
  }

  /// The server no longer knows this login (401): forget it on the phone.
  Future<void> expired() => _clear();

  Future<void> _clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in [_token, _phone, _name, _email, _photo]) {
      await prefs.remove(key);
    }
    state = null;
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, Session?>(SessionNotifier.new);
