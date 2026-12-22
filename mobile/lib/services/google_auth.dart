import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'api_client.dart';

/// The Google "Web client" id from Google Cloud → Credentials. The server checks that
/// the login was made for it (admin: الإعدادات → تسجيل الدخول في التطبيق).
/// Given at build time: --dart-define=GOOGLE_SERVER_CLIENT_ID=....apps.googleusercontent.com
///
/// Android also needs an "Android" client in the same Google Cloud project with the app's
/// package name and the SHA-1 of both the upload key and Play's app signing key.
const kGoogleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

/// "Sign in with Google" on the phone. The app only sends Google's ID token to our server.
class GoogleAuth {
  GoogleAuth._();

  /// An Android build made without GOOGLE_SERVER_CLIENT_ID: the button is off because of the
  /// build, not the phone.
  static bool get missingClientId =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android && kGoogleServerClientId.isEmpty;

  /// Android only for now (iOS needs its own client id in Info.plist; web is for development).
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android && kGoogleServerClientId.isNotEmpty;

  static Future<void>? _ready;

  static Future<void> _init() =>
      _ready ??= GoogleSignIn.instance.initialize(serverClientId: kGoogleServerClientId);

  /// Shows Google's account picker. Null when the user closed it.
  ///
  /// When Google refuses (wrong SHA-1, missing Android client, …) the user sees a simple
  /// message with a short code; Google's own text goes to the phone's log.
  static Future<String?> idToken() async {
    if (!supported) throw ApiException('الدخول بجوجل متاح من تطبيق الموبايل بس');
    final started = DateTime.now();
    try {
      await _init();
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) throw ApiException('جوجل مرجّعش بيانات الدخول، جرّب تاني');
      return token;
    } on GoogleSignInException catch (e) {
      debugPrint('Google sign-in failed: ${e.code} ${e.description}');
      if (e.code == GoogleSignInExceptionCode.canceled && !_refusedByGoogle(e, started)) {
        return null; // the user closed the account list
      }
      throw ApiException(_explain(e.code.name, e.description));
    } on ApiException {
      rethrow;
    } catch (e) {
      debugPrint('Google sign-in failed: $e');
      throw ApiException(_explain('error', e.toString()));
    }
  }

  /// "Canceled" is also what Google says when it refuses the app before showing any account
  /// (setup problems): that comes back at once, or with Google's own error number.
  static bool _refusedByGoogle(GoogleSignInException e, DateTime started) {
    final text = (e.description ?? '').toLowerCase();
    final quick = DateTime.now().difference(started) < const Duration(seconds: 2);
    return quick ||
        text.contains('[16]') ||
        text.contains('[10]') ||
        text.contains('reauth') ||
        text.contains('developer') ||
        text.contains('no credential');
  }

  /// What the user reads. The short code (Google's number, like 16, or its error name) is
  /// enough to tell a setup problem from a phone or network one in a screenshot.
  static String _explain(String code, String? description) {
    final number = RegExp(r'\[(\d+)\]').firstMatch(description ?? '')?.group(1);
    final hint = switch (code) {
      'uiUnavailable' => 'جوجل مقدرش يفتح اختيار الحساب على الموبايل ده.',
      'interrupted' => 'الدخول اتقطع، جرّب تاني.',
      _ => 'جرّب تاني كمان شوية.',
    };
    return 'مقدرناش ندخل بجوجل. $hint\n(كود ${number ?? code})';
  }

  /// Forgets the picked account, so the next login asks which one again.
  static Future<void> signOut() async {
    if (!supported) return;
    try {
      await _init();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Logging out of our server is what matters.
    }
  }
}
