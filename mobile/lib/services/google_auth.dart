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
  static Future<String?> idToken() async {
    if (!supported) throw ApiException('الدخول بجوجل متاح من تطبيق الموبايل بس');
    try {
      await _init();
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) throw ApiException('جوجل مرجّعش بيانات الدخول، جرّب تاني');
      return token;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      debugPrint('Google sign-in failed: ${e.code} ${e.description}');
      throw ApiException('مقدرناش ندخل بجوجل، جرّب تاني');
    }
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
