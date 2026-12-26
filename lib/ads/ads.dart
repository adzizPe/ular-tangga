import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../services/audio/sound.dart';
import 'policy.dart';

class Config {
  Config({
    this.banner = '',
    this.interstitial = '',
    this.origin = '',
    this.rewarded = '',
  });
  final String banner, interstitial, origin, rewarded;
  static Future<Config> read() async {
    if (!kReleaseMode) {
      return Config(
        banner: 'ca-app-pub-3940256099942544/9214589741',
        interstitial: 'ca-app-pub-3940256099942544/1033173712',
        rewarded: "ca-app-pub-3940256099942544/5224354917",
        origin: const String.fromEnvironment('SNAKES_ORIGIN'),
      );
    }
    final values = await Sound.channel.invokeListMethod<String>('config');
    if (values == null || values.length != 4) return Config();
    return Config(
      banner: values.first,
      interstitial: values[1],
      origin: values[2],
      rewarded: values[3],
    );
  }
}

class Ads extends ChangeNotifier {
  Ads(
    this.sound,
    this.config, {
    this.loadInterstitial = InterstitialAd.load,
    this.loadReward = RewardedAd.load,
  });
  final Future<void> Function({
    required String adUnitId,
    required AdRequest request,
    required InterstitialAdLoadCallback adLoadCallback,
  })
  loadInterstitial;
  final Future<void> Function({
    required String adUnitId,
    required AdRequest request,
    required RewardedAdLoadCallback rewardedAdLoadCallback,
  })
  loadReward;
  final Sound sound;
  final Config config;
  final _clock = Stopwatch()..start();
  late final policy = AdPolicy(() => _clock.elapsed);
  bool menu = false,
      foreground = true,
      consented = false,
      privacy = false,
      _busy = false,
      _loading = false,
      _alive = true;
  Timer? _later;
  int _attempts = 0;
  void _retry() {
    if (!_alive || _attempts >= 3 || _later?.isActive == true) return;
    _later = Timer(Duration(seconds: 30 * ++_attempts), () {
      if (consented) {
        preload();
      } else {
        consent();
      }
    });
  }

  int _generation = 0;
  bool get allowMenu =>
      menu && foreground && consented && !policy.showing && _alive;
  InterstitialAd? _cached;
  Duration? _loaded;
  void _audio(bool state) {
    sound.ad = state;
    sound.sync();
  }

  bool _eligible(int gen) => _alive && gen == _generation;
  void consent() {
    if (!menu || !foreground || _busy || config.banner.isEmpty || consented) {
      return;
    }
    _busy = true;
    final gen = _generation;
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(tagForUnderAgeOfConsent: true),
        () async {
          if (!_eligible(gen) || !menu || !foreground) {
            _busy = false;
            return;
          }
          _audio(true);
          try {
            await ConsentForm.loadAndShowConsentFormIfRequired((error) {
              _audio(false);
              // UMP dapat memakai status sesi sebelumnya saat formulir gagal.
              unawaited(_finish(gen));
            });
          } catch (_) {
            _audio(false);
            _busy = false;
          }
        },
        (_) => unawaited(_finish(gen)),
      );
    } catch (_) {
      _busy = false;
    }
  }

  Future<void> _finish(int gen) async {
    try {
      if (!_eligible(gen)) return;
      privacy =
          await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
      if (!await ConsentInformation.instance.canRequestAds() ||
          !_eligible(gen)) {
        return;
      }
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(
          maxAdContentRating: MaxAdContentRating.g,
          ageRestrictedTreatment: AgeRestrictedTreatment.child,
        ),
      );
      if (!_eligible(gen)) return;
      await MobileAds.instance.initialize();
      if (_eligible(gen)) {
        consented = true;
        _attempts = 0;
        preload();
      }
    } catch (_) {
      consented = false;
    } finally {
      _busy = false;
      if (!consented) _retry();
      if (_alive) notifyListeners();
    }
  }

  Future<void> options() async {
    if (!privacy || _busy) return;
    reset();
    _busy = true;
    _audio(true);
    final gen = _generation;
    try {
      await ConsentForm.showPrivacyOptionsForm((error) {
        _audio(false);
        if (error == null) {
          unawaited(_finish(gen));
        } else {
          _busy = false;
        }
      });
    } catch (_) {
      _busy = false;
      _audio(false);
    }
  }

  void reset() {
    _later?.cancel();
    _generation++;
    _cached?.dispose();
    _cached = null;
    consented = false;
    if (_alive) notifyListeners();
  }

  Future<void> preload() async {
    if (!_alive ||
        _loading ||
        !consented ||
        !foreground ||
        _cached != null ||
        policy.showing) {
      return;
    }
    final gen = _generation;
    _loading = true;
    try {
      await loadInterstitial(
        adUnitId: config.interstitial,
        request: const AdRequest(nonPersonalizedAds: true),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _loading = false;
            if (!_eligible(gen) || !consented) {
              ad.dispose();
              return;
            }
            _cached = ad;
            _attempts = 0;
            _loaded = _clock.elapsed;
          },
          onAdFailedToLoad: (error) {
            _retry();
            debugPrint("Interstisial AdMob : ${error.code}");
            _loading = false;
          },
        ),
      );
    } catch (_) {
      _loading = false;
      _retry();
    }
  }

  bool _rewardPending = false;
  Future<bool> reward(bool Function() visible) async {
    if (_rewardPending ||
        !consented ||
        !foreground ||
        policy.showing ||
        config.rewarded.isEmpty) {
      return false;
    }
    _rewardPending = true;
    final gen = _generation;
    final result = Completer<bool>();
    bool earned = false, started = false;
    RewardedAd? current;
    Timer? timeout;
    void finish() {
      if (result.isCompleted) return;
      timeout?.cancel();
      current?.dispose();
      if (started) {
        policy.dismiss();
        _audio(false);
      }
      _rewardPending = false;
      result.complete(earned);
    }

    timeout = Timer(const Duration(seconds: 12), finish);
    try {
      unawaited(
        loadReward(
          adUnitId: config.rewarded,
          request: const AdRequest(nonPersonalizedAds: true),
          rewardedAdLoadCallback: RewardedAdLoadCallback(
            onAdFailedToLoad: (error) {
              debugPrint('Reward AdMob : ${error.code}');
              finish();
            },
            onAdLoaded: (ad) {
              if (result.isCompleted) {
                ad.dispose();
                return;
              }
              current = ad;
              if (!_eligible(gen) ||
                  !consented ||
                  !foreground ||
                  policy.showing ||
                  !visible()) {
                finish();
                return;
              }
              timeout?.cancel();
              started = policy.showing = true;
              _audio(true);
              ad.fullScreenContentCallback = FullScreenContentCallback(
                onAdDismissedFullScreenContent: (_) => finish(),
                onAdFailedToShowFullScreenContent: (_, _) => finish(),
              );
              ad
                  .show(
                    onUserEarnedReward: (_, reward) {
                      earned = true;
                    },
                  )
                  .catchError((Object _) => finish());
            },
          ),
        ).catchError((Object _) => finish()),
      );
    } catch (_) {
      finish();
    }
    return result.future;
  }

  void proceed({required bool localResult, required VoidCallback next}) {
    if (policy.showing) return;
    final ad = _cached;
    if (!policy.take(
      localResult: localResult,
      foreground: foreground,
      ready:
          consented &&
          ad != null &&
          _clock.elapsed - _loaded! < const Duration(minutes: 55),
    )) {
      if (_loaded != null &&
          _clock.elapsed - _loaded! >= const Duration(minutes: 55)) {
        _cached?.dispose();
        _cached = null;
      }
      next();
      return;
    }
    _cached = null;
    _audio(true);
    bool done = false;
    void finish() {
      if (done) return;
      done = true;
      policy.dismiss();
      ad?.dispose();
      _audio(false);
      if (_alive) {
        next();
        preload();
      }
    }

    try {
      ad!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (_) => finish(),
        onAdFailedToShowFullScreenContent: (_, _) => finish(),
      );
      ad.show().catchError((Object _) => finish());
    } catch (_) {
      finish();
    }
  }

  @override
  void dispose() {
    _alive = false;
    reset();
    super.dispose();
  }
}

class MenuBanner extends StatefulWidget {
  const MenuBanner(this.ads, this.width, {super.key});
  final Ads ads;
  final int width;
  @override
  State<MenuBanner> createState() => _MenuBannerState();
}

class _MenuBannerState extends State<MenuBanner> {
  BannerAd? _ad;
  bool loaded = false;
  Timer? _retry;
  int failures = 0;

  void _retryLater() {
    if (!mounted || !widget.ads.allowMenu || failures >= 2) return;
    _retry?.cancel();
    failures++;
    _retry = Timer(Duration(seconds: 30 * failures), () {
      if (mounted && widget.ads.allowMenu && _ad == null) _load();
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final adaptive = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(
        widget.width,
      );
      final size =
          adaptive != null && adaptive.height <= 90 && adaptive.height > 0
          ? adaptive
          : AdSize.banner;
      if (!mounted || !widget.ads.allowMenu) return;

      _ad = BannerAd(
        size: size,
        adUnitId: widget.ads.config.banner,
        request: const AdRequest(nonPersonalizedAds: true),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (!mounted || !widget.ads.allowMenu || ad != _ad) {
              ad.dispose();
              return;
            }
            setState(() => loaded = true);
          },
          onAdFailedToLoad: (ad, error) {
            debugPrint("Banner AdMob : ${error.code}");
            ad.dispose();
            if (mounted && ad == _ad) {
              _retryLater();
              setState(() {
                _ad = null;
                loaded = false;
              });
            }
          },
        ),
      );
      setState(() {});
      await _ad!.load();
    } catch (_) {
      if (mounted) {
        _retryLater();
        setState(() {
          _ad?.dispose();
          _ad = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _retry?.cancel();
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !widget.ads.allowMenu) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: loaded ? AdWidget(ad: ad) : null,
      ),
    );
  }
}
