import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Google Play's in-app rating card ("قيّم التطبيق" without leaving the app).
///
/// Asked only after the user rated a dish 4–5 stars, from the second such cook on,
/// and at most once every 60 days. Google also limits how often the card really shows,
/// so a request may quietly show nothing.
class AppReview {
  AppReview._();

  static const _goodCooks = 'review_good_cooks';
  static const _askedAt = 'review_asked_at';
  static const _minGoodCooks = 2;
  static const _gap = Duration(days: 60);

  static bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// After a 4–5 star rating.
  static Future<void> afterGoodCook() async {
    if (!_supported) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final good = (prefs.getInt(_goodCooks) ?? 0) + 1;
      await prefs.setInt(_goodCooks, good);
      if (good < _minGoodCooks) return;
      final last = prefs.getInt(_askedAt);
      final now = DateTime.now();
      if (last != null && now.difference(DateTime.fromMillisecondsSinceEpoch(last)) < _gap) return;
      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;
      await prefs.setInt(_askedAt, now.millisecondsSinceEpoch);
      await review.requestReview();
    } catch (_) {
      // Never let the rating card get in the way.
    }
  }

  /// "قيّم التطبيق" in المزيد: the app's Play Store page. False when it couldn't open.
  static Future<bool> openStore() async {
    if (!_supported) return false;
    try {
      await InAppReview.instance.openStoreListing();
      return true;
    } catch (_) {
      return false;
    }
  }
}
