import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Turn on to see where the AdMob banners will go.
/// Off by default so the screens match the final design.
const bool kShowAdPlaceholders = false;

/// Placeholder for a 320x50 AdMob banner.
///
/// To go live:
///   1. flutter pub add google_mobile_ads
///   2. Add your AdMob App ID to AndroidManifest.xml and Info.plist
///   3. Call MobileAds.instance.initialize() in main()
///   4. Replace this widget's body with an AdWidget(ad: bannerAd)
///      using a BannerAd(size: AdSize.banner, adUnitId: ...).
/// Use Google's test ad unit IDs while developing.
class AdBannerSlot extends StatelessWidget {
  const AdBannerSlot({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kShowAdPlaceholders) return const SizedBox.shrink();

    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        label: 'مساحة إعلان',
        child: Center(
          child: Container(
            width: 320,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.borderStrong),
            ),
            child: Text(
              'إعلان · بانر AdMob · 320×50',
              style: TextStyle(fontSize: 12, color: p.muted),
            ),
          ),
        ),
      ),
    );
  }
}
