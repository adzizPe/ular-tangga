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
    if (!_alive || _later?.isActive == true) return;
    if (_attempts < 4) _attempts++;
    _later = Timer(Duration(seconds: 30 * _attempts), () {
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
  Completer<void>? _pending;
  String _status = '';
  String _banner = '', _interstitial = '', _video = '';
  String get rewardError => [
    if (!consented) _status.isEmpty ? 'AdMob belum siap. Coba lagi.' : _status,
    if (consented)
      _video.isEmpty ? 'Video belum selesai atau tidak tersedia.' : _video,
    if (_banner.isNotEmpty) _banner,
    if (_interstitial.isNotEmpty) _interstitial,
  ].join(' ');

  String _failure(String format, LoadAdError error) {
    debugPrint('AdMob $format ${error.domain} ${error.code} ${error.message}');
    final reason = error.domain != 'com.google.android.gms.ads'
        ? 'gagal dimuat'
        : switch (error.code) {
            1 => 'permintaan tidak valid',
            2 => 'periksa koneksi internet',
            3 => 'belum ada iklan yang tersedia',
            _ => 'gagal dimuat',
          };
    return '$format $reason (${error.code}).';
  }

  void _complete() {
    _busy = false;
    _pending?.complete();
    _pending = null;
    if (!consented) _retry();
    if (_alive) notifyListeners();
  }

  void consent({bool fromMission = false}) {
    if (!_alive ||
        (!menu && !fromMission) ||
        !foreground ||
        _busy ||
        config.banner.isEmpty) {
      return;
    }
    if (consented) {
      if (_later?.isActive != true) unawaited(preload());
      return;
    }
    _busy = true;
    _status = '';
    _pending = Completer<void>();
    final gen = _generation;
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(tagForUnderAgeOfConsent: true),
        () async {
          if (!_eligible(gen)) return;
          if (!foreground || (!menu && !fromMission)) {
            // A previously valid UMP choice may still permit SDK initialization.
            await _finish(gen);
            return;
          }
          _audio(true);
          try {
            await ConsentForm.loadAndShowConsentFormIfRequired((error) {
              _audio(false);
              if (error != null) {
                _status = 'Formulir Google gagal (${error.errorCode}).';
              }
              unawaited(_finish(gen));
            });
          } catch (_) {
            _audio(false);
            _status = 'Formulir Google tidak tersedia.';
            await _finish(gen);
          }
        },
        (error) {
          _status = 'Pemeriksaan Google gagal (UMP ${error.errorCode}).';
          unawaited(_finish(gen));
        },
      );
    } catch (_) {
      _status = 'Pemeriksaan Google gagal.';
      _complete();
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
        if (_status.isEmpty) {
          _status = 'Google belum mengizinkan permintaan iklan.';
        }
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
      _status = 'Inisialisasi AdMob gagal.';
      consented = false;
    } finally {
      if (_eligible(gen)) _complete();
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
        unawaited(_finish(gen));
      });
    } catch (_) {
      _audio(false);
      await _finish(gen);
    }
  }

  void reset() {
    _later?.cancel();
    _generation++;
    _pending?.complete();
    _pending = null;
    _busy = false;
    _readyVideo?.dispose();
    _readyVideo = null;
    _cached?.dispose();
    _cached = null;
    consented = false;
    if (_alive) notifyListeners();
  }

  Future<void> preload() async {
    if (_cached != null &&
        _clock.elapsed - _loaded! >= const Duration(minutes: 55)) {
      _cached?.dispose();
      _cached = null;
    }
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
    _record('Interstisial', 'Memuat…');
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
            _interstitial = '';
            _cached = ad;
            _record('Interstisial', 'Siap');
            _attempts = 0;
            _loaded = _clock.elapsed;
          },
          onAdFailedToLoad: (error) {
            _retry();
            _interstitial = _failure('Interstisial', error);
            _record('Interstisial', _interstitial);
            _loading = false;
          },
        ),
      );
    } catch (_) {
      _loading = false;
      _record('Interstisial', 'SDK gagal memuat iklan.');
      _retry();
    }
  }

  final diagnostics = ValueNotifier<int>(0);
  final _states = <String, String>{};
  final _impressions = <String, int>{};
  Duration? _checked;
  bool checking = false;
  bool get production => [
    config.banner,
    config.interstitial,
    config.rewarded,
  ].every((id) => id.startsWith('ca-app-pub-8957974802215246/'));
  String get sdkStatus => consented
      ? 'Diizinkan • SDK aktif'
      : _busy
      ? 'Memeriksa Google…'
      : _status.isEmpty
      ? 'Belum aktif'
      : _status;
  String status(String key) => _states[key] ?? 'Belum diminta';
  int impressions(String key) => _impressions[key] ?? 0;
  void _record(String key, String value) {
    if (!_alive) return;
    _states[key] = value;
    diagnostics.value++;
  }

  void _shown(String key) {
    _impressions[key] = impressions(key) + 1;
    _record(key, 'Tayang');
  }

  String checkMessage = '';
  Future<void> recheck() async {
    if (checking || !_alive || !foreground) return;
    if (_checked != null &&
        _clock.elapsed - _checked! < const Duration(seconds: 30)) {
      checkMessage =
          'Coba lagi dalam ${30 - (_clock.elapsed - _checked!).inSeconds} detik.';
      diagnostics.value++;
      return;
    }
    _checked = _clock.elapsed;
    checking = true;
    checkMessage = 'Memeriksa ketersediaan…';
    diagnostics.value++;
    try {
      if (!consented) {
        consent(fromMission: true);
        await _pending?.future.timeout(
          const Duration(seconds: 15),
          onTimeout: () {},
        );
      }
      if (_alive && consented && foreground) {
        unawaited(preload());
        await _prepareVideo();
      }
    } finally {
      checking = false;
      checkMessage = consented
          ? 'Banner diperiksa saat kembali ke menu.'
          : 'Belum dapat meminta iklan. Periksa status Google di atas.';
      if (_alive) diagnostics.value++;
    }
  }

  RewardedAd? _readyVideo;
  Duration? _videoTime;
  Future<void>? _videoLoad;
  Future<void> _prepareVideo() async {
    if (!consented || !_alive || !foreground || config.rewarded.isEmpty) return;
    if (_readyVideo != null &&
        _clock.elapsed - _videoTime! < const Duration(minutes: 55)) {
      return;
    }
    if (_videoLoad != null) return _videoLoad!;
    _readyVideo?.dispose();
    _readyVideo = null;
    _video = '';
    final gen = _generation;
    final done = Completer<void>();
    _videoLoad = done.future;
    _record('Video', 'Memuat…');
    void fail(String reason) {
      if (done.isCompleted) return;
      if (_eligible(gen)) {
        _video = reason;
        _record('Video', reason);
      }
      done.complete();
    }

    final timer = Timer(
      const Duration(seconds: 20),
      () => fail('Waktu tunggu video habis.'),
    );
    try {
      unawaited(
        loadReward(
          adUnitId: config.rewarded,
          request: const AdRequest(nonPersonalizedAds: true),
          rewardedAdLoadCallback: RewardedAdLoadCallback(
            onAdFailedToLoad: (e) => fail(_failure('Video', e)),
            onAdLoaded: (ad) {
              if (done.isCompleted || !_eligible(gen) || !consented) {
                ad.dispose();
                fail('Sesi berubah.');
                return;
              }
              _readyVideo = ad;
              _videoTime = _clock.elapsed;
              _record('Video', 'Siap ditonton di Misi');
              done.complete();
            },
          ),
        ).catchError((Object _) => fail('SDK gagal memuat video.')),
      );
    } catch (_) {
      fail('SDK gagal meminta video.');
    }
    await done.future;
    timer.cancel();
    _videoLoad = null;
  }

  bool _rewardPending = false;
  Future<bool> reward(bool Function() visible) async {
    if (!_alive ||
        _rewardPending ||
        !foreground ||
        policy.showing ||
        config.rewarded.isEmpty ||
        !visible()) {
      return false;
    }
    _rewardPending = true;
    try {
      if (!consented) {
        consent(fromMission: true);
        await _pending?.future.timeout(
          const Duration(seconds: 15),
          onTimeout: () {},
        );
      }
      if (!_alive || !consented || !foreground || !visible()) return false;
      await _prepareVideo();
      final ad = _readyVideo;
      if (ad == null ||
          !_alive ||
          !consented ||
          !foreground ||
          !visible() ||
          policy.showing) {
        return false;
      }
      _readyVideo = null;
      final result = Completer<bool>();
      bool earned = false;
      policy.showing = true;
      _audio(true);
      void finish() {
        if (result.isCompleted) return;
        ad.dispose();
        policy.dismiss();
        _audio(false);
        _record(
          'Video',
          earned
              ? 'Hadiah dikonfirmasi'
              : _video.isEmpty
              ? 'Ditutup tanpa hadiah'
              : _video,
        );
        result.complete(earned);
      }

      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdImpression: (_) => _shown('Video'),
        onAdDismissedFullScreenContent: (_) => finish(),
        onAdFailedToShowFullScreenContent: (_, e) {
          _video = 'Video gagal tampil (${e.code}).';
          finish();
        },
      );
      try {
        unawaited(
          ad
              .show(
                onUserEarnedReward: (_, reward) {
                  earned = true;
                },
              )
              .catchError((Object _) {
                _video = 'Video gagal tampil.';
                finish();
              }),
        );
      } catch (_) {
        _video = 'Video gagal tampil.';
        finish();
      }
      return await result.future;
    } finally {
      _rewardPending = false;
    }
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
        onAdImpression: (_) => _shown('Interstisial'),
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
    diagnostics.dispose();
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
    if (!mounted || !widget.ads.allowMenu) return;
    _retry?.cancel();
    if (failures < 4) failures++;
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

      widget.ads._record('Banner', 'Memuat…');
      _ad = BannerAd(
        size: size,
        adUnitId: widget.ads.config.banner,
        request: const AdRequest(nonPersonalizedAds: true),
        listener: BannerAdListener(
          onAdImpression: (_) => widget.ads._shown('Banner'),
          onAdLoaded: (ad) {
            if (!mounted || !widget.ads.allowMenu || ad != _ad) {
              ad.dispose();
              return;
            }
            widget.ads._banner = '';
            widget.ads._record('Banner', 'Dimuat');
            failures = 0;
            setState(() => loaded = true);
          },
          onAdFailedToLoad: (ad, error) {
            if (mounted) {
              widget.ads._banner = widget.ads._failure('Banner', error);
              widget.ads._record('Banner', widget.ads._banner);
            }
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
        widget.ads._record('Banner', 'SDK gagal memuat iklan.');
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
