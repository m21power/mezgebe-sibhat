import 'package:flutter/material.dart';
import 'package:unity_levelplay_mediation/unity_levelplay_mediation.dart';
import 'adService.dart';

/// Replaces the old AdMob BannerAd + AdWidget.
///
/// Shows nothing until LevelPlay has initialized, and collapses if the banner
/// fails to load. Pass [decoration] to style the bar behind the banner
/// (colour, top border, ...).
class BannerAdWidget extends StatelessWidget {
  final BoxDecoration? decoration;
  const BannerAdWidget({super.key, this.decoration});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AdService().adsReady,
      builder: (context, ready, _) {
        if (!ready) return const SizedBox.shrink();
        return _Banner(decoration: decoration);
      },
    );
  }
}

class _Banner extends StatefulWidget {
  final BoxDecoration? decoration;
  const _Banner({this.decoration});
  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> with LevelPlayBannerAdViewListener {
  final _bannerKey = GlobalKey<LevelPlayBannerAdViewState>();
  final LevelPlayAdSize _adSize = LevelPlayAdSize.BANNER;
  bool _failed = false;

  @override
  Widget build(BuildContext context) {
    if (_failed) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        decoration: widget.decoration,
        alignment: Alignment.center,
        height: _adSize.height.toDouble(),
        child: SizedBox(
          width: _adSize.width.toDouble(),
          height: _adSize.height.toDouble(),
          child: LevelPlayBannerAdView(
            key: _bannerKey,
            adUnitId: AdService.bannerAdUnitId,
            adSize: _adSize,
            listener: this,
            onPlatformViewCreated: () => _bannerKey.currentState?.loadAd(),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _bannerKey.currentState?.destroy();
    super.dispose();
  }

  @override
  void onAdLoaded(LevelPlayAdInfo adInfo) {}
  @override
  void onAdLoadFailed(LevelPlayAdError error) {
    debugPrint('Banner failed to load: $error');
    if (mounted) setState(() => _failed = true);
  }

  @override
  void onAdDisplayed(LevelPlayAdInfo adInfo) {}
  @override
  void onAdDisplayFailed(LevelPlayAdInfo adInfo, LevelPlayAdError error) {}
  @override
  void onAdClicked(LevelPlayAdInfo adInfo) {}
  @override
  void onAdExpanded(LevelPlayAdInfo adInfo) {}
  @override
  void onAdCollapsed(LevelPlayAdInfo adInfo) {}
  @override
  void onAdLeftApplication(LevelPlayAdInfo adInfo) {}
}
