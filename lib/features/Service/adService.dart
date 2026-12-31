import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:mezgebe_sibhat/core/navigator_key.dart';
import 'package:mezgebe_sibhat/features/Service/consent_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unity_levelplay_mediation/unity_levelplay_mediation.dart';

// Keep these imports: DbKey (bottom of file) needs dbPartA-dbPartD from one of them.
import 'package:mezgebe_sibhat/features/songs/data/models/server_model.dart';
import 'package:mezgebe_sibhat/features/songs/domain/repository/song_repo.dart';
import 'package:mezgebe_sibhat/features/songs/domain/usecases/change_theme_usecase.dart';
import 'package:mezgebe_sibhat/features/songs/domain/usecases/submit_feedback_usecase.dart';
import 'dart:convert';
import 'dart:io';

class AdService
    with
        LevelPlayInitListener,
        LevelPlayInterstitialAdListener,
        WidgetsBindingObserver {
  static final AdService _instance = AdService._internal();
  factory AdService() => _instance;
  AdService._internal();

  // ---- FILL THESE IN FROM THE LEVELPLAY DASHBOARD (Setup > Ad units) ----
  static const String appKey = '26cd61f95';
  static const String interstitialAdUnitId = 'csvalrxy4gk6apqa';
  static const String bannerAdUnitId = 'bhyahuibshra4kd9';
  static const String rewardedAdUnitId = 'v97afxebojudkln6';
  static const Duration adFreeDuration = Duration(hours: 1);
  static const Duration adFreeMax = Duration(hours: 3); // cap when stacking
  static const String _adFreeKey = 'ad_free_until_ms';
  // -----------------------------------------------------------------------
  /// DEBUG ONLY: set true when you want the LevelPlay test suite.
  static const bool _showTestSuite = false;
  // ---- Resume ad rules (tweak these) ----
  /// User must have been away from the app at least this long.
  static const Duration resumeMinAway = Duration(seconds: 30);

  /// Minimum gap between any two interstitials (resume or download).
  static const Duration resumeCooldown = Duration(minutes: 3);
  // ---------------------------------------

  // ---- Daily download quota ----
  static const int freeDownloadsPerDay = 5;
  static const int bonusPerRewardedAd = 2;
  static const String _dlDateKey = 'dl_quota_date';
  static const String _dlUsedKey = 'dl_used_today';
  static const String _dlBonusKey = 'dl_bonus_today';

  String _dlDate = '';
  int _dlUsed = 0;
  int _dlBonus = 0;

  /// UI can listen to this to show "3 downloads left".
  final ValueNotifier<int> downloadsLeft = ValueNotifier<int>(
    freeDownloadsPerDay,
  );

  bool get canDownload {
    _rollDayIfNeeded();
    return downloadsLeft.value > 0;
  }

  String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  void _rollDayIfNeeded() {
    final today = _today();
    if (_dlDate != today) {
      _dlDate = today;
      _dlUsed = 0;
      _dlBonus = 0;
      _publishQuota();
      _saveQuota();
    }
  }

  void _publishQuota() {
    downloadsLeft.value = (freeDownloadsPerDay + _dlBonus - _dlUsed).clamp(
      0,
      999,
    );
  }

  Future<void> _loadDownloadQuota(SharedPreferences prefs) async {
    _dlDate = prefs.getString(_dlDateKey) ?? '';
    _dlUsed = prefs.getInt(_dlUsedKey) ?? 0;
    _dlBonus = prefs.getInt(_dlBonusKey) ?? 0;
    _rollDayIfNeeded();
    _publishQuota();
  }

  Future<void> _saveQuota() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_dlDateKey, _dlDate);
    await p.setInt(_dlUsedKey, _dlUsed);
    await p.setInt(_dlBonusKey, _dlBonus);
  }

  /// Call once a download has actually SUCCEEDED.
  void consumeDownload() {
    _rollDayIfNeeded();
    _dlUsed++;
    _publishQuota();
    _saveQuota();
  }

  /// Optional hook: return false to skip the resume ad
  /// (for example while a song is playing).
  bool Function()? canShowResumeAd;

  LevelPlayInterstitialAd? _interstitialAd;
  VoidCallback? _onInterstitialDone;

  bool _adsInitialized = false;
  bool _initStarted = false;

  DateTime? _backgroundedAt;
  DateTime? _lastInterstitialAt;
  bool _isShowingAd = false;

  /// UI can listen to this to build banner ads only when ready.
  final ValueNotifier<bool> adsReady = ValueNotifier<bool>(false);
  LevelPlayRewardedAd? _rewardedAd;
  late final _RewardedListener _rewardedListener = _RewardedListener(this);
  Timer? _adFreeTimer;
  DateTime? _adFreeUntil;

  final ValueNotifier<Duration> adFreeRemaining = ValueNotifier(Duration.zero);
  final ValueNotifier<bool> rewardedReady = ValueNotifier(false);
  bool get isAdFree => adFreeRemaining.value > Duration.zero;

  // Kept so existing code compiles (the old consent form no longer exists).
  bool get isShowingConsentForm => false;
  bool get adsInitialized => _adsInitialized;

  int _downloadCounter = 0;
  int get downloadCounter => _downloadCounter;

  // ---------------------------------------------------------------------------
  // INIT
  // ---------------------------------------------------------------------------
  static const String _consentKey = 'ad_personalization_consent_v1';
  static const String _regionKey = 'consent_region_required';
  static const String _regionAtKey = 'consent_region_checked_at';

  /// DEBUG ONLY: always show the dialog, ignoring cache and saved answer.
  /// Has no effect in release builds.
  static const bool _forceDialogInDebug = false;

  // EU + EEA + UK + Switzerland (+ UK-linked territories)
  static const Set<String> _consentCountries = {
    'AT',
    'BE',
    'BG',
    'HR',
    'CY',
    'CZ',
    'DK',
    'EE',
    'FI',
    'FR',
    'DE',
    'GR',
    'HU',
    'IE',
    'IT',
    'LV',
    'LT',
    'LU',
    'MT',
    'NL',
    'PL',
    'PT',
    'RO',
    'SK',
    'SI',
    'ES',
    'SE',
    'IS',
    'LI',
    'NO',
    'GB',
    'CH',
    'GI',
    'JE',
    'GG',
    'IM',
  };

  bool _needsConsent(String code) => _consentCountries.contains(code);

  Future<void> _applyConsent(bool value) async {
    await LevelPlayPrivacySettings.setGDPRConsent(value);
  }

  Future<void> init() async {
    if (_initStarted) return;
    _initStarted = true;

    WidgetsBinding.instance.addObserver(this);

    final prefs = await SharedPreferences.getInstance();
    await _restoreAdFree(prefs);
    await _loadDownloadQuota(prefs); // <-- add
    final forceAsk = kDebugMode && _forceDialogInDebug;
    final saved = forceAsk ? null : prefs.getBool(_consentKey);
    debugPrint('Consent saved value: $saved');
    if (saved != null) {
      await _applyConsent(saved);
    } else if (await _isConsentRegion(
      prefs,
      ignoreCache: forceAsk || kDebugMode,
    )) {
      final choice = await _askConsent();
      debugPrint('Consent dialog answer: $choice');
      if (choice != null) {
        await prefs.setBool(_consentKey, choice);
        await _applyConsent(choice);
      } else {
        // Dialog couldn't be shown: don't save anything, ask again next launch.
        // For this session, be safe and treat it as declined.
        await _applyConsent(false);
      }
    }

    if (kDebugMode && _showTestSuite) {
      LevelPlay.setMetaData({
        'is_test_suite': ['enable'],
      });
    }

    final request = LevelPlayInitRequest.builder(appKey).build();
    await LevelPlay.init(initRequest: request, initListener: this);
  }

  Future<bool> _isConsentRegion(
    SharedPreferences prefs, {
    bool ignoreCache = false,
  }) async {
    final cached = prefs.getBool(_regionKey);
    final checkedAt = prefs.getInt(_regionAtKey);
    final fresh =
        checkedAt != null &&
        DateTime.now().millisecondsSinceEpoch - checkedAt <
            const Duration(days: 7).inMilliseconds;
    if (!ignoreCache && cached != null && fresh) return cached;

    final code = await _lookupCountry();
    debugPrint('Consent region lookup: $code');
    if (code == null) return cached ?? true; // can't tell: ask, to be safe

    final required = _needsConsent(code);
    await prefs.setBool(_regionKey, required);
    await prefs.setInt(_regionAtKey, DateTime.now().millisecondsSinceEpoch);
    return required;
  }

  Future<String?> _lookupCountry() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.getUrl(
        Uri.parse('https://www.cloudflare.com/cdn-cgi/trace'),
      );
      final res = await req.close().timeout(const Duration(seconds: 4));
      final body = await res.transform(utf8.decoder).join();
      for (final line in body.split('\n')) {
        if (line.startsWith('loc=')) {
          final code = line.substring(4).trim().toUpperCase();
          return code == 'XX' ? null : code;
        }
      }
    } catch (e) {
      debugPrint('Region lookup failed: $e');
    } finally {
      client.close(force: true);
    }
    return null;
  }

  Future<bool> isPrivacyOptionsRequired() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_consentKey) != null ||
        (prefs.getBool(_regionKey) ?? false);
  }

  /// Waits briefly for the Navigator to exist (first frame may not be ready).
  Future<BuildContext?> _waitForOverlayContext() async {
    for (var i = 0; i < 20; i++) {
      final ctx = navigatorKey.currentState?.overlay?.context;
      if (ctx != null) return ctx;
      await Future.delayed(const Duration(milliseconds: 250));
    }
    return null;
  }

  Future<bool?> getSavedConsent() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_consentKey);
  }

  /// Used by the Settings switch.
  Future<void> setConsentChoice(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_consentKey, value);
    await _applyConsent(value);
  }

  Future<void> showPrivacyOptionsForm() async {
    final choice = await _askConsent();
    if (choice == null) return;
    await setConsentChoice(choice);
  }

  /// Returns true/false for the user's choice, or null if it couldn't be shown.
  Future<bool?> _askConsent() async {
    final ctx = await _waitForOverlayContext();
    if (ctx == null || !ctx.mounted) {
      debugPrint('Consent dialog: navigator not ready');
      return null;
    }

    return showDialog<bool>(
      context: ctx,
      barrierDismissible: false,
      builder: (_) => const PopScope(canPop: false, child: ConsentDialog()),
    );
  }

  @override
  void onInitSuccess(LevelPlayConfiguration configuration) {
    _adsInitialized = true;
    _interstitialAd = LevelPlayInterstitialAd(adUnitId: interstitialAdUnitId);
    _interstitialAd!.setListener(this);
    loadInterstitial();
    _rewardedAd = LevelPlayRewardedAd(adUnitId: rewardedAdUnitId);
    _rewardedAd!.setListener(_rewardedListener);
    loadRewarded();
    adsReady.value = true;
    debugPrint('LevelPlay initialized successfully.');
    if (kDebugMode && _showTestSuite) LevelPlay.launchTestSuite();
  }

  @override
  void onInitFailed(LevelPlayInitError error) {
    debugPrint('LevelPlay init failed: $error');
  }

  // ---------------------------------------------------------------------------
  // APP RESUME AD (LevelPlay has no App Open format, so we use an interstitial)
  // ---------------------------------------------------------------------------
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Ignore the pause caused by our own ad opening.
      if (!_isShowingAd) _backgroundedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_maybeShowResumeAd());
    }
  }

  Future<void> _maybeShowResumeAd() async {
    final away = _backgroundedAt;
    _backgroundedAt = null;
    if (!_adsInitialized || _isShowingAd || away == null) return;

    final now = DateTime.now();
    if (now.difference(away) < resumeMinAway) return;

    final last = _lastInterstitialAt;
    if (last != null && now.difference(last) < resumeCooldown) return;

    final hook = canShowResumeAd;
    if (hook != null && !hook()) return;

    await showInterstitial();
  }

  // ---------------------------------------------------------------------------
  // INTERSTITIAL
  // ---------------------------------------------------------------------------
  void loadInterstitial() {
    if (!_adsInitialized) return;
    _interstitialAd?.loadAd();
  }

  /// Shows an interstitial if one is ready. Returns true if it was shown.
  /// [onDone] runs after the ad is closed (or fails to display), so the
  /// caller can resume audio, etc.
  Future<bool> showInterstitial({VoidCallback? onDone}) async {
    if (isAdFree) return false;
    final ad = _interstitialAd;
    if (ad == null || _isShowingAd) return false;
    if (await ad.isAdReady()) {
      _onInterstitialDone = onDone;
      _isShowingAd = true;
      _lastInterstitialAt = DateTime.now();
      ad.showAd();
      return true;
    }
    loadInterstitial();
    return false;
  }

  void _finishInterstitial() {
    _isShowingAd = false;
    _lastInterstitialAt = DateTime.now();
    final cb = _onInterstitialDone;
    _onInterstitialDone = null;
    cb?.call();
  }

  void incrementDownloadCount() {
    _downloadCounter++;
  }

  void resetDownloadCount() {
    _downloadCounter = 0;
  }

  @override
  void onAdLoaded(LevelPlayAdInfo adInfo) {
    debugPrint('Interstitial Ad Loaded Successfully');
  }

  @override
  void onAdLoadFailed(LevelPlayAdError error) {
    debugPrint('Interstitial failed to load: $error');
  }

  @override
  void onAdDisplayed(LevelPlayAdInfo adInfo) {}

  @override
  void onAdDisplayFailed(LevelPlayAdError error, LevelPlayAdInfo adInfo) {
    loadInterstitial();
    _finishInterstitial();
  }

  @override
  void onAdClicked(LevelPlayAdInfo adInfo) {}

  @override
  void onAdClosed(LevelPlayAdInfo adInfo) {
    loadInterstitial(); // preload the next one
    _finishInterstitial();
  }

  @override
  void onAdInfoChanged(LevelPlayAdInfo adInfo) {}

  // ---------------------------------------------------------------------------
  // OLD APP OPEN API: kept as no-ops so app_lifecycle_reactor.dart still compiles.
  // The resume ad is handled by didChangeAppLifecycleState above.
  // ---------------------------------------------------------------------------
  void loadAppOpenAd() {}
  void showAppOpenAdIfAvailable() {}
  // ---------------- REWARDED + AD-FREE TIMER ----------------
  void loadRewarded() {
    if (!_adsInitialized) return;
    rewardedReady.value = false;
    _rewardedAd?.loadAd();
  }

  bool _rewardForDownloads = false;
  bool _downloadRewardEarned = false;
  Completer<bool>? _downloadRewardCompleter;

  /// Shows a rewarded ad that grants +2 downloads.
  /// Resolves true if the user earned the reward, false otherwise.
  Future<bool> watchAdForDownloads() async {
    final ad = _rewardedAd;
    if (ad == null || _isShowingAd) return false;
    if (!await ad.isAdReady()) {
      loadRewarded();
      return false;
    }
    _rewardForDownloads = true;
    _downloadRewardEarned = false;
    _downloadRewardCompleter = Completer<bool>();
    _isShowingAd = true;
    ad.showAd();
    return _downloadRewardCompleter!.future;
  }

  void _onRewardEarned() {
    if (_rewardForDownloads) {
      _downloadRewardEarned = true;
      _rollDayIfNeeded();
      _dlBonus += bonusPerRewardedAd;
      _publishQuota();
      _saveQuota();
    } else {
      _grantAdFree(); // existing ad-free behaviour, untouched
    }
  }

  /// Returns false if the ad isn't ready (show a message in the UI).
  Future<bool> showRewardedForAdFree() async {
    final ad = _rewardedAd;
    if (ad == null || _isShowingAd) return false;
    if (!await ad.isAdReady()) {
      loadRewarded();
      return false;
    }
    _isShowingAd = true; // stops the resume ad from firing when we come back
    ad.showAd();
    return true;
  }

  void _onRewardedFinished() {
    _isShowingAd = false;
    _lastInterstitialAt = DateTime.now();

    final c = _downloadRewardCompleter;
    if (c != null && !c.isCompleted) c.complete(_downloadRewardEarned);
    _downloadRewardCompleter = null;
    _downloadRewardEarned = false;
    _rewardForDownloads = false;

    loadRewarded();
  }

  Future<void> _grantAdFree() async {
    final now = DateTime.now();
    final current = _adFreeUntil;
    final base = (current != null && current.isAfter(now)) ? current : now;
    var until = base.add(adFreeDuration);
    final cap = now.add(adFreeMax);
    if (until.isAfter(cap)) until = cap;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_adFreeKey, until.millisecondsSinceEpoch);
    _startAdFree(until);
  }

  Future<void> _restoreAdFree(SharedPreferences prefs) async {
    final ms = prefs.getInt(_adFreeKey);
    if (ms == null) return;
    var until = DateTime.fromMillisecondsSinceEpoch(ms);
    final cap = DateTime.now().add(adFreeMax);
    if (until.isAfter(cap)) until = cap; // guards against clock tampering
    _startAdFree(until);
  }

  void _startAdFree(DateTime until) {
    _adFreeUntil = until;
    _adFreeTimer?.cancel();
    _tick();
    if (adFreeRemaining.value > Duration.zero) {
      _adFreeTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  void _tick() {
    final until = _adFreeUntil;
    final left = until == null
        ? Duration.zero
        : until.difference(DateTime.now());
    if (left <= Duration.zero) {
      _adFreeTimer?.cancel();
      _adFreeTimer = null;
      _adFreeUntil = null;
      adFreeRemaining.value = Duration.zero;
      SharedPreferences.getInstance().then((p) => p.remove(_adFreeKey));
      loadInterstitial();
    } else {
      adFreeRemaining.value = left > adFreeMax ? adFreeMax : left;
    }
  }
}

class _RewardedListener implements LevelPlayRewardedAdListener {
  _RewardedListener(this._s);
  final AdService _s;

  @override
  void onAdLoaded(LevelPlayAdInfo adInfo) => _s.rewardedReady.value = true;

  @override
  void onAdLoadFailed(LevelPlayAdError error) {
    debugPrint('Rewarded failed to load: $error');
    _s.rewardedReady.value = false;
    Future.delayed(const Duration(seconds: 30), _s.loadRewarded);
  }

  @override
  void onAdDisplayed(LevelPlayAdInfo adInfo) {}

  @override
  void onAdDisplayFailed(LevelPlayAdError error, LevelPlayAdInfo adInfo) =>
      _s._onRewardedFinished();

  @override
  void onAdClicked(LevelPlayAdInfo adInfo) {}

  @override
  void onAdClosed(LevelPlayAdInfo adInfo) => _s._onRewardedFinished();

  @override
  void onAdInfoChanged(LevelPlayAdInfo adInfo) {}

  @override
  void onAdRewarded(LevelPlayReward reward, LevelPlayAdInfo adInfo) =>
      _s._onRewardEarned();
}

class DbKey {
  static String get value {
    return dbPartC + dbPartA + dbPartB + dbPartD;
  }
}
