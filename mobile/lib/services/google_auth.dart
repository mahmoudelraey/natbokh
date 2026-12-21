import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
  /// When Google refuses (wrong SHA-1, missing Android client, …) the error says why: Google's
  /// own code and text, so the setup can be fixed from what the screen shows.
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
      throw ApiException(_explain(e.code.name, e.description, await _appSha1()));
    } on ApiException {
      rethrow;
    } catch (e) {
      debugPrint('Google sign-in failed: $e');
      throw ApiException(_explain('error', e.toString(), await _appSha1()));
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

  static const _signature = MethodChannel('natbokh/app_signature');

  /// The SHA-1 of the key this installed copy is signed with (MainActivity.kt). Google login
  /// only works when an Android client in Google Cloud has the same one.
  static Future<String> _appSha1() async {
    try {
      final list = await _signature.invokeListMethod<String>('sha1');
      return (list == null || list.isEmpty) ? '?' : list.join(' / ');
    } catch (_) {
      return '?';
    }
  }

  static String _explain(String code, String? description, String appSha1) {
    final hint = switch (code) {
      'clientConfigurationError' || 'providerConfigurationError' =>
        'غالبًا الـ Android client في Google Cloud ناقص أو الـ SHA-1 بتاعه غلط.',
      'uiUnavailable' => 'جوجل مقدرش يفتح اختيار الحساب على الموبايل ده.',
      'interrupted' => 'الدخول اتقطع، جرّب تاني.',
      'canceled' =>
        'جوجل قفل قبل ما يظهر الحسابات: غالبًا الـ SHA-1 أو اسم الباكدج في الـ Android client مش مطابق، أو الـ client لسه جديد (استنى شوية).',
      _ => 'جرّب تاني، ولو فضلت ابعت الرسالة دي.',
    };
    final details = (description == null || description.trim().isEmpty) ? '' : '\n${description.trim()}';
    final id = kGoogleServerClientId.length > 16 ? '${kGoogleServerClientId.substring(0, 16)}…' : kGoogleServerClientId;
    return 'مقدرناش ندخل بجوجل. $hint\n(Google: $code$details · client $id)\nSHA-1 بتاع النسخة دي:\n$appSha1';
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
