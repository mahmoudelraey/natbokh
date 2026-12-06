import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Google AdMob setup.
///
/// Ad unit ids come from the build (`--dart-define=ADMOB_BANNER_ANDROID=...`).
/// Without them the app uses Google's **test** ads, which are safe to tap.
/// Never tap your own real ads: AdMob can close the account for it.
class Ads {
  Ads._();

  // Google's demo ad units (developers.google.com/admob/android/test-ads).
  static const _testBannerAndroid = 'ca-app-pub-3940256099942544/9214589741';
  static const _testBannerIos = 'ca-app-pub-3940256099942544/2435281174';

  static const _bannerAndroid =
      String.fromEnvironment('ADMOB_BANNER_ANDROID', defaultValue: _testBannerAndroid);
  static const _bannerIos = String.fromEnvironment('ADMOB_BANNER_IOS', defaultValue: _testBannerIos);

  /// Ads only exist in the Android and iOS apps (not on web/desktop).
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  static String get bannerUnitId =>
      defaultTargetPlatform == TargetPlatform.iOS ? _bannerIos : _bannerAndroid;

  /// Banners wait for this: consent asked (where the law requires it) and the SDK started.
  static final ValueNotifier<bool> ready = ValueNotifier(false);

  static bool _started = false;

  /// Called once at app start; doesn't block the first screen.
  static Future<void> init() async {
    if (!supported || _started) return;
    _started = true;
    try {
      // Never keep ads waiting forever on the consent service.
      await _askConsentIfRequired().timeout(const Duration(seconds: 10), onTimeout: () {});
      if (await ConsentInformation.instance.canRequestAds()) {
        // Family-safe ads only: "G" = suitable for general audiences (no dating,
        // suggestive or mature ads). Set before the SDK loads any ad.
        await MobileAds.instance.updateRequestConfiguration(
          RequestConfiguration(maxAdContentRating: MaxAdContentRating.g),
        );
        await MobileAds.instance.initialize();
        ready.value = true;
      }
    } catch (e) {
      debugPrint('Ads not started: $e');
    }
  }

  /// Google's consent message (UMP). It only appears where the law requires it
  /// (e.g. Europe and the UK); elsewhere this finishes right away.
  static Future<void> _askConsentIfRequired() {
    final done = Completer<void>();
    void finish([Object? _]) {
      if (!done.isCompleted) done.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired(finish),
      finish,
    );
    return done.future;
  }
}
