import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../services/ads.dart';

/// An AdMob banner as wide as the screen (anchored adaptive). Shows nothing
/// until an ad has loaded, on web, or when ads can't be shown, so the layout
/// never has an empty box.
class AdBannerSlot extends StatefulWidget {
  const AdBannerSlot({super.key, this.topPadding = 16});

  /// Space above the banner, so it never sits right under a button
  /// (AdMob counts ads next to buttons as "accidental clicks").
  final double topPadding;

  @override
  State<AdBannerSlot> createState() => _AdBannerSlotState();
}

class _AdBannerSlotState extends State<AdBannerSlot> {
  BannerAd? _ad;
  AdSize? _size;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    Ads.ready.addListener(_onReady);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  void _onReady() => _load();

  Future<void> _load() async {
    if (!Ads.supported || !Ads.ready.value || _ad != null || _loading || !mounted) return;
    _loading = true;
    // Screens have about 20px padding on each side.
    final width = (MediaQuery.sizeOf(context).width - 40).truncate();
    final size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);
    if (!mounted || size == null) {
      _loading = false;
      return;
    }
    final ad = BannerAd(
      adUnitId: Ads.bannerUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _ad = ad as BannerAd;
            _size = size;
          });
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          _loading = false; // try again next time the screen opens
        },
      ),
    );
    await ad.load();
  }

  @override
  void dispose() {
    Ads.ready.removeListener(_onReady);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    final size = _size;
    if (ad == null || size == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: widget.topPadding),
      child: Semantics(
        label: 'إعلان',
        child: Center(
          child: SizedBox(
            width: size.width.toDouble(),
            height: size.height.toDouble(),
            child: AdWidget(ad: ad),
          ),
        ),
      ),
    );
  }
}
