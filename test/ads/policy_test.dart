import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:ular_tangga/ads/policy.dart';
import 'package:ular_tangga/ads/ads.dart';
import 'package:ular_tangga/services/audio/sound.dart';
import 'package:ular_tangga/services/storage/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineConsent extends Fake implements ConsentInformation {
  int requests = 0;
  int checks = 0;
  @override
  void requestConsentInfoUpdate(
    ConsentRequestParameters params,
    OnConsentInfoUpdateSuccessListener successListener,
    OnConsentInfoUpdateFailureListener failureListener,
  ) {
    expect(params.tagForUnderAgeOfConsent, true);
    requests++;
    failureListener(FormError(errorCode: 2, message: 'Offline'));
  }

  @override
  Future<PrivacyOptionsRequirementStatus>
  getPrivacyOptionsRequirementStatus() async =>
      PrivacyOptionsRequirementStatus.notRequired;
  @override
  Future<bool> canRequestAds() async {
    checks++;
    return false;
  }
}

class _DelayedConsent extends _OfflineConsent {
  late OnConsentInfoUpdateSuccessListener resolve;
  @override
  void requestConsentInfoUpdate(
    ConsentRequestParameters params,
    OnConsentInfoUpdateSuccessListener successListener,
    OnConsentInfoUpdateFailureListener failureListener,
  ) {
    requests++;
    resolve = successListener;
  }
}

class TestAd extends Fake implements InterstitialAd {
  @override
  FullScreenContentCallback<InterstitialAd>? fullScreenContentCallback;
  int shown = 0, disposed = 0;
  bool fail = false;
  @override
  Future<void> show() async {
    shown++;
    if (fail) throw StateError('Gagal ditampilkan');
  }

  @override
  Future<void> dispose() async {
    disposed++;
  }
}

class RewardFixture extends Fake implements RewardedAd {
  @override
  FullScreenContentCallback<RewardedAd>? fullScreenContentCallback;
  bool grant = false;
  int shown = 0;
  @override
  Future<void> show({
    required OnUserEarnedRewardCallback onUserEarnedReward,
  }) async {
    shown++;
    if (grant) {
      onUserEarnedReward(this, RewardItem(1, 'coin'));
    }
    fullScreenContentCallback!.onAdDismissedFullScreenContent!(this);
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  test(
    'Misi hanya menerima reward dari callback AdMob saat panel aktif',
    () async {
      SharedPreferences.setMockInitialValues({});
      final previous = ConsentInformation.instance;
      ConsentInformation.instance = _OfflineConsent();
      addTearDown(() => ConsentInformation.instance = previous);
      final fixture = RewardFixture();
      final ads = Ads(
        Sound(Settings(await SharedPreferences.getInstance())),
        await Config.read(),
        loadReward:
            ({
              required adUnitId,
              required request,
              required rewardedAdLoadCallback,
            }) async {
              expect(request.nonPersonalizedAds, true);
              rewardedAdLoadCallback.onAdLoaded(fixture);
            },
      );
      addTearDown(ads.dispose);
      expect(await ads.reward(() => true), false);
      expect(ads.rewardError, contains('UMP 2'));
      ads.consented = true;
      await ads.recheck();
      expect(ads.status('Video'), 'Siap ditonton di Misi');
      expect(ads.impressions('Video'), 0);
      expect(fixture.shown, 0);
      expect(await ads.reward(() => false), false);
      expect(fixture.shown, 0);
      expect(await ads.reward(() => true), false);
      fixture.grant = true;
      expect(await ads.reward(() => true), true);
      expect(ads.policy.showing, false);
      expect(ads.sound.ad, false);
    },
  );

  test('konfigurasi pengujian hanya memakai unit contoh', () async {
    final config = await Config.read();
    expect(config.rewarded, 'ca-app-pub-3940256099942544/5224354917');
    expect(config.banner, 'ca-app-pub-3940256099942544/9214589741');
    expect(config.interstitial, 'ca-app-pub-3940256099942544/1033173712');
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'UMP aman untuk semua usia dan tidak meminta iklan jika belum diizinkan',
    () async {
      final previous = ConsentInformation.instance;
      final consent = _OfflineConsent();
      ConsentInformation.instance = consent;
      addTearDown(() => ConsentInformation.instance = previous);
      SharedPreferences.setMockInitialValues({});
      final settings = Settings(await SharedPreferences.getInstance());
      final ads = Ads(Sound(settings), await Config.read())..menu = true;
      addTearDown(ads.dispose);
      ads.consent();
      expect(settings.db.containsKey('adult'), isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(consent.requests, 1);
      expect(consent.checks, 1);
      expect(ads.allowMenu, false);
      expect(ads.consented, false);
      ads.menu = false;
      ads.consent();
      expect(consent.requests, 1);
    },
  );
  test(
    'Misi menunggu pemeriksaan menu yang masih berlangsung tanpa permintaan ganda',
    () async {
      final previous = ConsentInformation.instance;
      final consent = _DelayedConsent();
      ConsentInformation.instance = consent;
      addTearDown(() => ConsentInformation.instance = previous);
      SharedPreferences.setMockInitialValues({});
      final ads = Ads(
        Sound(Settings(await SharedPreferences.getInstance())),
        await Config.read(),
      )..menu = true;
      addTearDown(ads.dispose);
      ads.consent();
      ads.menu = false;
      final result = ads.reward(() => true);
      consent.resolve();
      expect(await result, false);
      expect(consent.requests, 1);
      expect(consent.checks, 1);
      expect(ads.rewardError, contains('belum mengizinkan'));
    },
  );
  test(
    'muatan terlambat tidak menampilkan iklan saat bermain atau setelah keluar',
    () async {
      SharedPreferences.setMockInitialValues({'adult': true});
      late InterstitialAdLoadCallback pending;
      final ads = Ads(
        Sound(Settings(await SharedPreferences.getInstance())),
        Config(),
        loadInterstitial:
            ({
              required adUnitId,
              required request,
              required adLoadCallback,
            }) async {
              pending = adLoadCallback;
            },
      );
      ads.consented = true;
      ads.policy
        ..action()
        ..action();
      int calls = 0;
      await ads.preload();
      ads.proceed(localResult: true, next: () => calls++);
      final ad = TestAd();
      pending.onAdLoaded(ad);
      expect(calls, 1);
      expect(ad.shown, 0);
      ads.policy.newMatch();
      ads.proceed(localResult: false, next: () => calls++);
      expect(ad.shown, 0);
      ads.proceed(localResult: true, next: () => calls++);
      expect(ad.shown, 1);
      expect(ads.sound.ad, true);
      ads.proceed(localResult: true, next: () => calls++);
      ad.fullScreenContentCallback!.onAdDismissedFullScreenContent!(ad);
      ad.fullScreenContentCallback!.onAdDismissedFullScreenContent!(ad);
      expect(calls, 3);
      expect(ads.sound.ad, false);
      expect(ad.disposed, 1);
      await ads.preload();
      ads.dispose();
      final lateAd = TestAd();
      pending.onAdLoaded(lateAd);
      expect(lateAd.disposed, 1);
      expect(lateAd.shown, 0);
    },
  );
  test('gagal tampil memulihkan audio dan meneruskan satu aksi', () async {
    SharedPreferences.setMockInitialValues({'adult': true});
    final ad = TestAd()..fail = true;
    final ads = Ads(
      Sound(Settings(await SharedPreferences.getInstance())),
      Config(),
      loadInterstitial:
          ({
            required adUnitId,
            required request,
            required adLoadCallback,
          }) async {
            adLoadCallback.onAdLoaded(ad);
          },
    );
    ads.consented = true;
    ads.policy
      ..action()
      ..action();
    await ads.preload();
    int calls = 0;
    ads.proceed(localResult: true, next: () => calls++);
    await Future<void>.delayed(Duration.zero);
    expect(ads.sound.ad, false);
    expect(calls, 1);
    expect(ad.disposed, 1);
    ads.dispose();
  });
  test('hanya jeda hasil lokal, sekali, 15 detik DAN dua aksi', () {
    int ms = 0;
    final p = AdPolicy(() => Duration(milliseconds: ms));
    bool take({bool local = true, bool foreground = true, bool ready = true}) =>
        p.take(localResult: local, foreground: foreground, ready: ready);
    p
      ..action()
      ..action();
    expect(take(local: false), false);
    expect(take(foreground: false), false);
    expect(take(), true);
    expect(take(), false);
    p.dismiss();
    ms = 14999;
    p
      ..newMatch()
      ..action()
      ..action();
    expect(take(), false);
    ms = 15000;
    expect(take(), false);
    p.newMatch();
    expect(take(), true);
    p.dismiss();
    ms = 30000;
    p
      ..newMatch()
      ..action();
    expect(take(), false);
    p
      ..newMatch()
      ..action();
    expect(take(ready: false), false);
    expect(take(), false);
  });
  test('tanpa izin atau iklan siap, aksi lanjut langsung sekali', () async {
    SharedPreferences.setMockInitialValues({});
    final ads = Ads(
      Sound(Settings(await SharedPreferences.getInstance())),
      Config(),
    );
    int calls = 0;
    ads.proceed(localResult: true, next: () => calls++);
    expect(calls, 1);
    expect(ads.allowMenu, false);
    expect(ads.sound.ad, false);
    ads.dispose();
  });
}
