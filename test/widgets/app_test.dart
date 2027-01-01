import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;
import 'dart:ui' as ui;
import 'package:google_mobile_ads/google_mobile_ads.dart'
    show
        ConsentInformation,
        ConsentRequestParameters,
        OnConsentInfoUpdateSuccessListener,
        OnConsentInfoUpdateFailureListener;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ular_tangga/ads/ads.dart';
import 'package:ular_tangga/core/assets/art.dart';
import 'package:ular_tangga/game/board/board.dart';
import 'package:ular_tangga/game/dice/cube.dart';
import 'package:ular_tangga/game/models/match_state.dart';
import 'package:ular_tangga/main.dart';
import 'package:ular_tangga/multiplayer/api.dart';
import 'package:ular_tangga/multiplayer/arena.dart';
import 'package:ular_tangga/multiplayer/session.dart';
import 'package:ular_tangga/screens/gameplay/game.dart';
import 'package:ular_tangga/screens/main_menu/rewards.dart';
import 'package:ular_tangga/screens/online_lobby/lobby.dart';
import 'package:ular_tangga/services/storage/wallet.dart';
import 'package:ular_tangga/widgets/rimba.dart' show dialog;
import 'package:ular_tangga/services/audio/sound.dart';
import 'package:ular_tangga/services/storage/settings.dart';
import 'package:ular_tangga/services/storage/attendance.dart';
import 'package:ular_tangga/widgets/player_card.dart';

const shot = ValueKey('shot');

class _SpinTicket extends Fake implements Random {
  _SpinTicket(this.ticket);
  final int ticket;
  @override
  int nextInt(int max) => ticket;
}

Finder get boardPaint => find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is BoardPainter,
);

void expectFacing(WidgetTester t, Finder object, {required bool top}) {
  final box = t.renderObject<RenderBox>(object);
  final a = box.localToGlobal(Offset.zero);
  final b = box.localToGlobal(const Offset(1, 1));
  // Teks di dalam FittedBox boleh diperkecil. Periksa arah kedua sumbu.
  final sign = top ? -1 : 1;
  expect((b.dx - a.dx) * sign, greaterThan(0));
  expect((b.dy - a.dy) * sign, greaterThan(0));
  expect(b.dx - a.dx, closeTo(b.dy - a.dy, .001));
}

void checkFourSeats(WidgetTester t, {int? self}) {
  expect(find.byTooltip('Emote lainnya'), findsNothing);
  for (final e in emotes) {
    expect(find.byTooltip(e), findsNothing);
  }
  final cards = t.widgetList<PlayerCard>(find.byType(PlayerCard)).toList();
  expect(cards.map((card) => card.seat).toSet(), {0, 1, 2, 3});
  final board = t.getRect(boardPaint);
  for (final card in cards) {
    final bounds = t.getRect(find.byWidget(card));
    final index = (card.seat - (self ?? 0)) % 4;
    final top = self == null ? index >= 2 : index == 1 || index == 2;
    expect(bounds.overlaps(board), isFalse);
    expect(bounds.center.dy < board.center.dy, top);
    expect(
      bounds.center.dx < board.center.dx,
      self == null ? index.isEven : index < 2,
    );
    expect(
      t.getSize(find.byWidget(card)),
      t.getSize(find.byType(PlayerCard).first),
    );
    expectFacing(t, find.byWidget(card), top: self == null && top);
    final button = t.getRect(find.byKey(card.origin));
    expect(button.shortestSide, greaterThanOrEqualTo(47.999));
    expect(bounds.contains(button.center), isTrue);
  }
}

class _PendingConsent extends Fake implements ConsentInformation {
  @override
  void requestConsentInfoUpdate(
    ConsentRequestParameters params,
    OnConsentInfoUpdateSuccessListener successListener,
    OnConsentInfoUpdateFailureListener failureListener,
  ) {}
}

class _NoSession extends Fake implements Vault {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String? value) async {}
}

class _RoomFixture extends Fake implements Api {
  String kind = 'private';
  int rolls = 0;
  bool closed = false;
  int leaves = 0;
  String? mic;
  @override
  Future<Json> request(String path, String token, [Json? body]) async {
    if (path.contains('social')) {
      if (body?['kind'] == 'voice') {
        mic = body!['enabled'] ? body['session'] : null;
      }
      return {
        'events': [],
        'voices': [
          if (mic != null) {'seat': 2, 'session': mic},
        ],
      };
    }
    if (body?['action'] == 'leave') {
      leaves++;
      return {'left': true};
    }
    if (body?['action'] == 'roll') rolls++;
    final playing = body?['action'] == 'start' || rolls > 0;
    final game = MatchState([25, 38, 46, 15], turn: 2);
    return {
      'code': '12345678',
      'kind': kind,
      'capacity': 4,
      'hostSeat': 2,
      'seat': 2,
      'revision': closed
          ? 10
          : playing
          ? 2 + rolls
          : 1,
      'serverTime': 1000 + 30000 * rolls,
      'expiresAt': 300000,
      'status': closed
          ? 'closed'
          : playing
          ? 'playing'
          : 'lobby',
      'reason': '',
      'deadline': playing ? 61000 + 30000 * rolls : null,
      'members': [
        for (final (i, name) in ['Raka', 'Intan', 'Ayu', 'Bagas'].indexed)
          {'name': name, 'seat': i, 'ready': true, 'connected': true},
      ],
      'game': playing ? (rolls > 0 ? game.roll(2) : game).toJson() : null,
    };
  }

  @override
  void close() {}
}

Future<void> screenshot(
  WidgetTester tester,
  String name, {
  bool settle = true,
}) async {
  if (Platform.environment['SNAKES_SHOTS'] != '1') return;
  if (settle) await tester.pumpAndSettle();
  final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(shot));
  await tester.runAsync(() async {
    final img = await box.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    await Directory('.work/shots').create(recursive: true);
    await File(
      '.work/shots/$name.png',
    ).writeAsBytes(data!.buffer.asUint8List());
    img.dispose();
  });
}

Future<(Ads, Textures)> setup(
  WidgetTester t, {
  int? attended,
  String origin = '',
  String banner = '',
}) async {
  // Layanan Play tidak berjalan di lingkungan tes widget.
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(UpdateGate.channel, (_) async => 0);
  addTearDown(
    () => messenger.setMockMethodCallHandler(UpdateGate.channel, null),
  );
  final today = DateTime.now();
  SharedPreferences.setMockInitialValues({
    Attendance.storageKey: attended == null
        ? [Attendance.dateKey(today)]
        : [
            for (int i = attended; i > 0; i--)
              Attendance.dateKey(
                DateTime(today.year, today.month, today.day - i),
              ),
          ],
  });
  final ads = Ads(
    Sound(Settings(await SharedPreferences.getInstance())),
    Config(origin: origin, banner: banner),
  );
  final textures = Textures();
  await t.runAsync(textures.load);
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(390, 844);
  addTearDown(t.view.reset);
  return (ads, textures);
}

Future<void> loadImages(WidgetTester tester) async {
  final ctx = tester.element(find.byType(Scaffold).first);
  await tester.runAsync(() async {
    final assets = await AssetManifest.loadFromAssetBundle(rootBundle);
    await Future.wait(
      assets
          .listAssets()
          .where((name) => name != confetti && name.startsWith('assets/images'))
          .expand<ImageProvider>(
            (name) => [
              AssetImage(name),
              if (name == trophy) ResizeImage(AssetImage(name), height: 360),
              if (name.contains('/emoji/'))
                ResizeImage(AssetImage(name), width: 160),
              if (name.contains('/dice/') || name.contains('/store/'))
                ResizeImage(AssetImage(name), width: 96),
              if (name.contains('/store/') ||
                  name.contains('/Latar/') ||
                  name.contains('backgrounds/') ||
                  name.contains('/dice/'))
                ResizeImage(AssetImage(name), width: 156),
              if (name.contains('/popup/')) ExactAssetImage(name, scale: 4),
            ],
          )
          .map((image) => precacheImage(image, ctx)),
    );
  });
  await tester.pumpAndSettle();
}

Future<void> gameScreen(
  WidgetTester t,
  Ads ads,
  Textures textures,
  MatchState game, {
  Mode mode = Mode.local,
  int die = 5,
}) async {
  await t.pumpWidget(
    RepaintBoundary(
      key: shot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Fredoka'),
        home: Game(
          ads: ads,
          textures: textures,
          mode: mode,
          initial: game,
          die: () => die,
        ),
      ),
    ),
  );
  await t.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    for (final (name, path) in [
      ('Fredoka', 'fredoka'),
      ('Lilita', 'lilitaone'),
      ('Jost', 'jost-variable'),
      ('Cormorant', 'cormorant-garamond-bold'),
      ('Barlow', 'barlow-condensed-bold'),
    ]) {
      await (FontLoader(
        name,
      )..addFont(rootBundle.load('assets/fonts/$path.ttf'))).load();
    }
  });
  testWidgets(
    'Badge Menyusul tidak menutup judul atau membuka panel pada layar kecil',
    (t) async {
      final previous = ConsentInformation.instance;
      ConsentInformation.instance = _PendingConsent();
      addTearDown(() => ConsentInformation.instance = previous);
      final (ads, tex) = await setup(t, banner: 'contoh');
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      t.view.physicalSize = const Size(320, 568);
      t.view.padding = const FakeViewPadding(top: 24, bottom: 18);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.0, 1.7]) {
        t.platformDispatcher.textScaleFactorTestValue = scale;
        await t.pumpAndSettle();
        final badges = find.text('Menyusul');
        expect(badges, findsNWidgets(2));
        for (final (i, title) in ['Rank', 'Turnamen'].indexed) {
          final titleBounds = t.getRect(find.text(title));
          final badgeBounds = t.getRect(badges.at(i));
          expect(
            titleBounds.overlaps(badgeBounds),
            isFalse,
            reason: '$title pada skala $scale',
          );
          await t.tapAt(badgeBounds.center);
          await t.pumpAndSettle();
          expect(find.bySemanticsLabel('Main Online'), findsOneWidget);
        }
        await screenshot(t, 'menu-kecil-$scale');
        expect(t.takeException(), isNull);
      }
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Titik merah di atas ikon tetap bisa disentuh dan kembali untuk misi baru',
    (t) async {
      final (ads, tex) = await setup(t);
      final w = ads.sound.settings.wallet;
      final won = MatchState([94, 0]).roll(6);
      await w.record(won, self: 0, online: false, friend: true);
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      Finder dot(String name) => find.byKey(ValueKey('badge-$name'));
      Future<bool?> redAt(Offset point) => t.runAsync(() async {
        final box = t.renderObject<RenderRepaintBoundary>(find.byKey(shot));
        final image = await box.toImage();
        try {
          final pixels = await image.toByteData();
          final index = (point.dy.floor() * image.width + point.dx.floor()) * 4;
          return pixels!.getUint8(index) > 190 &&
              pixels.getUint8(index + 1) < 95 &&
              pixels.getUint8(index + 2) < 100;
        } finally {
          image.dispose();
        }
      });
      await screenshot(t, 'badge-hadiah');
      for (final size in [const Size(320, 568), const Size(390, 844)]) {
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        for (final key in ['Misi', 'Spin', 'Pengaturan']) {
          final rect = t.getRect(dot(key));
          final button = t.getRect(find.bySemanticsLabel(key));
          expect(rect.shortestSide, greaterThanOrEqualTo(14));
          expect(button.intersect(rect), rect);
          expect(await redAt(rect.center), isTrue, reason: '$key pada $size');
        }
      }
      final missionPoint = t.getCenter(dot('Misi'));
      await t.tapAt(missionPoint);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Tutup').last);
      await t.pumpAndSettle();
      expect(dot('Misi'), findsNothing);
      expect(await redAt(missionPoint), isFalse);
      await screenshot(t, 'misi-dibaca');
      await w.record(won, self: 0, online: true, friend: false);
      await t.pumpAndSettle();
      expect(dot('Misi'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Pengingat dimulai setelah absensi, menghormati pilihan dan menyinkronkan hadiah',
    (t) async {
      final (ads, tex) = await setup(t, attended: 0);
      final w = ads.sound.settings.wallet;
      const channel = MethodChannel('com.games.ulartangga/reminders');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var starts = 0;
      var enabled = false;
      final updates = <Map>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'rewards') {
          updates.add(call.arguments as Map);
          return null;
        }
        if (call.method == 'start') starts++;
        if (call.method == 'setEnabled') enabled = call.arguments as bool;
        return enabled;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      expect(starts, 0);
      await t.tap(find.text('Kembali ke menu'));
      await t.pumpAndSettle();
      expect(starts, 1);
      expect(updates.last['coinDay'], w.today);
      await t.tap(find.text('Pengaturan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Pengingat harian'));
      await t.pumpAndSettle();
      expect(enabled, isTrue);
      await screenshot(t, 'pengingat');
      await t.tap(find.text('Pengingat harian'));
      await t.pumpAndSettle();
      expect(enabled, isFalse);
      await t.tap(find.text('Klaim'));
      await t.pumpAndSettle();
      expect(updates.last['giftDay'], w.today);
      await t.tap(find.byTooltip('Tutup').last);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('badge-Pengaturan')), findsNothing);
      expect(starts, 1);
      await t.pumpWidget(const SizedBox());
    },
  );
  for (final (i, sector) in spinSlots.indexed) {
    testWidgets('Spin menempatkan petak $i tepat di bawah penunjuk', (t) async {
      final (ads, tex) = await setup(t);
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      final start = spinSlots.take(i).fold<int>(0, (n, s) => n + s.weight);
      final context = t.element(find.byType(Scaffold).first);
      dialog<void>(context, DailySpin(ads, random: _SpinTicket(start)));
      await t.pumpAndSettle();
      final reward = sector.reward;
      final icon = find.byKey(ValueKey('sector-$i'));
      expect(
        find.descendant(
          of: icon,
          matching: find.bySemanticsLabel(reward.label),
        ),
        findsOneWidget,
      );
      if (i == 2) await screenshot(t, 'rimba-spin');
      await t.tap(find.text('Putar Gratis'));
      await t.pump();
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      final zonk = reward == SpinReward.zonk;
      expect(find.text(zonk ? 'Belum beruntung' : 'Selamat!'), findsOneWidget);
      expect(find.byKey(const ValueKey('prize-icon')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('prize-label')),
          matching: find.text(reward.label),
        ),
        findsOneWidget,
      );
      if (i == 2 || i == 1) {
        await screenshot(t, zonk ? 'spin-zonk' : 'rimba-hasil', settle: false);
      }
      await t.tap(find.text('Lanjutkan'));
      await t.pumpAndSettle();
      final wheel = find.descendant(
        of: find.byType(DailySpin),
        matching: find.byType(RotationTransition),
      );
      expect(t.getCenter(icon).dx, closeTo(t.getCenter(wheel).dx, .01));
      expect(t.getCenter(icon).dy, lessThan(t.getCenter(wheel).dy));
      expect(find.textContaining('bisa zonk'), findsOneWidget);
      await screenshot(t, 'putaran-$i');
      if (i == 2 || i == 1) {
        await screenshot(t, zonk ? 'spin-zonk-roda' : 'spin-berhenti');
      }
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets('menu Rimba 9 dan layar progres', (t) async {
    final (ads, tex) = await setup(t);
    await t.pumpWidget(RepaintBoundary(key: shot, child: UlarTangga(ads, tex)));
    await loadImages(t);
    expect(find.bySemanticsLabel('Ekspedisi'), findsNothing);
    expect(find.byKey(const ValueKey('badge-Spin')), findsOneWidget);
    await screenshot(t, 'rimba-menu');
    for (final (key, file) in [
      ('Profil Pemain', 'profil'),
      ('Spin', 'spin'),
      ('Misi', 'harian'),
      ('Koleksi', 'koleksi'),
      ('Vs Komputer', 'mode'),
      ('Main Online', 'online'),
    ]) {
      await t.tap(find.bySemanticsLabel(key));
      await t.pumpAndSettle();
      if (key != 'Spin') await screenshot(t, 'rimba-$file');
      if (key == 'Vs Komputer') {
        expect(find.text('Mode:'), findsOneWidget);
        expect(find.text('(mode biasa)'), findsOneWidget);
        for (final v in [...Variant.values.skip(1), Variant.classic]) {
          await t.tap(find.byTooltip('Mode berikutnya'));
          await t.pumpAndSettle();
          expect(find.text(v.label), findsOneWidget);
          expect(find.text(v.info), findsOneWidget);
          if (v == Variant.blitz) await screenshot(t, 'pilih-blitz');
        }
        await t.tap(find.byTooltip('Mode sebelumnya'));
        await t.pumpAndSettle();
        expect(find.text(Variant.team.label), findsOneWidget);
      }
      if (key == 'Spin') {
        expect(find.text('Peluang hadiah'), findsNothing);
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final ticks = <DateTime>[];
        messenger.setMockMethodCallHandler(Sound.channel, (call) async {
          if (call.method == 'play' && call.arguments == 'spin-tick') {
            ticks.add(t.binding.clock.now());
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(Sound.channel, null),
        );
        await t.tap(find.text('Putar Gratis'));
        await t.pump();
        for (var i = 0; i < 244; i++) {
          await t.pump(const Duration(milliseconds: 16));
        }
        expect(ticks.length, inInclusiveRange(32, 40));
        expect(
          ticks.last.difference(ticks[ticks.length - 2]),
          greaterThan(ticks[2].difference(ticks[1])),
        );
        final zonk = find.text('Belum beruntung').evaluate().isNotEmpty;
        expect(find.text('Selamat!'), zonk ? findsNothing : findsOneWidget);
        expect(find.byKey(const ValueKey('prize-icon')), findsOneWidget);
        expect(ads.sound.settings.wallet.freeSpin, isFalse);
        await t.tap(find.text('Lanjutkan'));
        await t.pumpAndSettle();
        await t.runAsync(() => tex.load(ads.sound.settings.wallet.dice));
      }
      if (key == 'Misi') {
        expect(find.textContaining('Buka peti'), findsNothing);
        expect(find.textContaining('Room Card'), findsNothing);
      }
      await t.tap(find.byTooltip('Tutup').last);
      await t.pumpAndSettle();
      if (key == 'Spin') {
        expect(find.byKey(const ValueKey('badge-Spin')), findsNothing);
      }
    }
    await t.pumpWidget(const SizedBox());
  });
  for (final variant in [
    Variant.blitz,
    Variant.power,
    Variant.twin,
    Variant.survival,
    Variant.team,
    Variant.chaos,
  ]) {
    testWidgets('Mode baru ${variant.name}', (t) async {
      final (ads, tex) = await setup(t);
      await gameScreen(
        t,
        ads,
        tex,
        MatchState.start(variant == Variant.team ? 4 : 2, variant: variant),
      );
      await loadImages(t);
      await t.tap(find.text('Lempar'));
      await t.pump();
      if ([Variant.power, Variant.twin].contains(variant)) {
        await t.pump(const Duration(milliseconds: 180));
        await screenshot(t, 'rimba-${variant.name}', settle: false);
        if (variant == Variant.power) {
          await t.tap(find.text('Lewati lawan'));
        } else {
          await t.tap(find.byTooltip('Pilih 5').first);
        }
        await t.pump();
      }
      await t.pump(const Duration(seconds: 5));
      await t.pump();
      expect(ads.sound.settings.load(Mode.local)?.rolls, 1);
      if (variant != Variant.power && variant != Variant.twin) {
        await screenshot(t, 'rimba-${variant.name}');
      }
      await t.pumpWidget(const SizedBox());
    });
  }
  test('absensi satu kali per tanggal dan hadiah tetap tersimpan', () async {
    SharedPreferences.setMockInitialValues({});
    final db = await SharedPreferences.getInstance();
    final calendar = Attendance(db);
    final first = DateTime(2026, 12, 25);
    expect(
      await Future.wait([calendar.record(first), calendar.record(first)]),
      [true, false],
    );
    expect(await calendar.record(DateTime(2026, 12, 25, 23, 59)), false);
    expect(await calendar.record(DateTime(2026, 12, 24)), false);
    for (int index = 1; index < 14; index++) {
      expect(calendar.earned, false);
      expect(await calendar.record(DateTime(2026, 12, 26 + index)), true);
    }
    final restored = Attendance(db);
    expect(restored.earned, true);
    expect(restored.count, 14);
    expect(await restored.record(DateTime(2027, 2, 1)), false);
    expect(restored.count, 14);
  });

  for (final day in [1, 8, 14]) {
    testWidgets('absensi hari $day, buka otomatis sekali dan akses kalender', (
      t,
    ) async {
      final (ads, tex) = await setup(t, attended: day - 1);
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      expect(find.text('Absensi harian'), findsOneWidget);
      expect(find.text('Hari 1–7'), findsOneWidget);
      expect(find.textContaining('Absensi otomatis sekali'), findsNothing);
      expect(find.text('Hari 8–14'), findsOneWidget);
      expect(
        find.text('Hadiah hari ke-14 terbuka!'),
        day == 14 ? findsOneWidget : findsNothing,
      );
      expect(ads.menu, false);
      expect(ads.sound.settings.wallet.coins, 5);
      expect(ads.sound.settings.wallet.cards, day == 14 ? 1 : 0);
      await screenshot(t, 'absen-$day');
      await t.tap(find.text('Kembali ke menu'));
      await t.pumpAndSettle();
      final button = find.byTooltip('Absensi harian');
      expect(t.getCenter(button).dx, lessThan(60));
      expect(t.getCenter(button).dy, lessThan(350));
      expect(find.byTooltip('Informasi'), findsNothing);
      if (day == 14) await screenshot(t, 'lencana');
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(state);
      }
      await t.pumpAndSettle();
      expect(find.text('Absensi harian'), findsNothing);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.text('Absensi harian'), findsOneWidget);
      expect(Attendance(ads.sound.settings.db).count, day);
      for (final size in [const Size(320, 568), const Size(568, 320)]) {
        t.view.physicalSize = size;
        t.platformDispatcher.textScaleFactorTestValue = 1.7;
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
      t.platformDispatcher.clearTextScaleFactorTestValue();
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets('ketukan memberi bunyi dan panel tampil pada frame pertama', (
    t,
  ) async {
    final (ads, tex) = await setup(t);
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(Sound.channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(Sound.channel, null));
    await t.pumpWidget(RepaintBoundary(key: shot, child: UlarTangga(ads, tex)));
    await loadImages(t);
    await t.tap(find.text('Bantuan'));
    await t.pump();
    expect(find.text('Cara bermain'), findsOneWidget);
    expect(
      calls.where((c) => c.method == 'play' && c.arguments == 'click'),
      hasLength(1),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Tutup'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Vs Komputer'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mulai baru'));
    await t.pumpAndSettle();
    expect(ads.sound.game, true);
    await t.tap(find.byTooltip('Menu Utama'));
    await t.pumpAndSettle();
    expect(ads.sound.game, false);
    expect(
      calls.where((c) => c.method == 'sync').map((c) => c.arguments['game']),
      containsAllInOrder([false, true, false]),
    );
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Koleksi membedakan pratinjau, pembelian dan pemakaian', (
    t,
  ) async {
    final (ads, tex) = await setup(t);
    final wallet = ads.sound.settings.wallet;
    await t.pumpWidget(RepaintBoundary(key: shot, child: UlarTangga(ads, tex)));
    await loadImages(t);
    await t.tap(find.bySemanticsLabel('Koleksi'));
    await t.pumpAndSettle();
    expect(find.text('Sedang dipakai'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('collect-d3')));
    await t.pumpAndSettle();
    expect(find.text('Kurang 195 koin'), findsOneWidget);
    expect(wallet.dice, 0);
    await wallet.grant('fixture_cosmetic_1', 300);
    await t.pumpAndSettle();
    await screenshot(t, 'koleksi-dadu');
    await t.tap(find.text('Beli dan pakai • 200 koin'));
    await t.pumpAndSettle();
    expect(find.text('Harga 200 koin • Sisa 105 koin'), findsOneWidget);
    await screenshot(t, 'koleksi-beli');
    await t.tap(find.text('Batal'));
    await t.pumpAndSettle();
    expect(wallet.coins, 305);
    await t.tap(find.text('Beli dan pakai • 200 koin'));
    await t.pumpAndSettle();
    await t.tap(find.text('Beli • 200 koin'));
    await t.pumpAndSettle();
    expect(wallet.dice, 3);
    expect(wallet.coins, 105);
    await t.tap(find.byKey(const ValueKey('collect-d0')));
    await t.pumpAndSettle();
    await t.tap(find.text('Pakai'));
    await t.pumpAndSettle();
    expect(wallet.dice, 0);
    expect(wallet.coins, 105);
    await t.tap(find.text('Profil'));
    await t.pumpAndSettle();
    await screenshot(t, 'koleksi-profil');
    await t.tap(find.text('Beli dan pakai • 40 koin'));
    await t.pumpAndSettle();
    await t.tap(find.text('Beli • 40 koin'));
    await t.pumpAndSettle();
    expect(wallet['f'], 1);
    await t.tap(find.text('Lepas'));
    await t.pumpAndSettle();
    expect(wallet['f'], 0);
    expect(wallet.coins, 65);
    await t.tap(find.byKey(const ValueKey('collect-f2')));
    await t.pumpAndSettle();
    expect(find.text('Hadiah turnamen • Menyusul'), findsOneWidget);
    for (final tab in ['Latar', 'Efek']) {
      await t.tap(find.text(tab));
      await t.pumpAndSettle();
      await screenshot(t, 'koleksi-$tab');
    }
    t.view.physicalSize = const Size(320, 568);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('collect-g1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Beli dan pakai • 35 koin'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Mikrofon Tim 2 vs 2 tersedia tanpa Room Card dan tetap mati sampai disetujui',
    (t) async {
      final (ads, tex) = await setup(t);
      final fixture = _RoomFixture()
        ..kind = 'team'
        ..rolls = 1;
      final o = Online(fixture, _NoSession(), automatic: false);
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      Navigator.of(t.element(find.byType(Scaffold))).push(
        MaterialPageRoute<void>(
          builder: (_) => Lobby(ads, tex, createOnline: () => o),
        ),
      );
      await t.pumpAndSettle();
      await o.enter('match', 'Ayu', 4, kind: 'team');
      await t.pumpAndSettle();
      expect(o.room!.public, isTrue);
      expect(fixture.mic, isNull);
      expect(ads.sound.settings.wallet.cards, 0);
      final settings = ads.sound.settings;
      await settings.setVoiceAccess(VoiceAccess.friends);
      await t.tap(find.byTooltip('Gabung suara'));
      await t.pumpAndSettle();
      expect(find.text('Gabung suara?'), findsNothing);
      expect(find.text('Hanya Room Teman • Aktif'), findsOneWidget);
      await t.tap(find.text('Semua mode online'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '01012020');
      await t.tap(find.text('Simpan akses'));
      await t.pumpAndSettle();
      expect(find.text('Akses belum aktif'), findsOneWidget);
      expect(fixture.mic, isNull);
      expect(settings.voiceAccess, VoiceAccess.friends);
      await t.tap(find.text('Kembali'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Gabung suara'));
      await t.pumpAndSettle();
      await t.tap(find.text('Semua mode online'));
      await t.pumpAndSettle();
      expect(find.text('Semua mode online'), findsOneWidget);
      await t.enterText(find.byType(TextField), '01011990');
      await t.tap(find.text('Simpan akses'));
      await t.pumpAndSettle();
      expect(settings.voiceAccess, VoiceAccess.all);
      expect(find.text('Gabung suara?'), findsOneWidget);
      expect(fixture.mic, isNull);
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Gabung suara'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('lawan yang belum kamu kenal'),
        findsOneWidget,
      );
      await screenshot(t, 'mic-arena');
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      expect(fixture.mic, isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Arena dan Room Teman terpisah, saldo tampil di kedua tab', (
    t,
  ) async {
    final (ads, tex) = await setup(t);
    await t.pumpWidget(RepaintBoundary(key: shot, child: UlarTangga(ads, tex)));
    await loadImages(t);
    final o = Online(ArenaApi(), _NoSession(), automatic: false);
    Navigator.of(t.element(find.byType(Scaffold))).push(
      MaterialPageRoute<void>(
        builder: (_) => Lobby(ads, tex, createOnline: () => o),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Cari Lawan'), findsOneWidget);
    expect(find.text('Nickname'), findsOneWidget);
    expect(find.text('Tim 2 vs 2'), findsOneWidget);
    expect(find.text('Buat Room'), findsNothing);
    expect(find.text('0 Room Card'), findsOneWidget);
    await screenshot(t, 'arena-publik');
    await t.tap(find.text('Room Teman'));
    await t.pumpAndSettle();
    expect(find.text('Buat Room'), findsOneWidget);
    expect(find.text('Cari Lawan'), findsNothing);
    expect(find.text('Tim 2 vs 2'), findsNothing);
    expect(find.text('5 koin'), findsOneWidget);
    expect(find.text('0 Room Card'), findsOneWidget);
    await screenshot(t, 'arena-teman');
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Penutupan dari tamu menghentikan game host dan membersihkan sesi di balik dialog',
    (t) async {
      final (ads, tex) = await setup(t);
      final fixture = _RoomFixture();
      final o = Online(fixture, _NoSession(), automatic: false);
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      final wallet = ads.sound.settings.wallet;
      await wallet.claimGift();
      Navigator.of(t.element(find.byType(Scaffold))).push(
        MaterialPageRoute<void>(
          builder: (_) => Lobby(ads, tex, createOnline: () => o),
        ),
      );
      await t.pumpAndSettle();
      await o.enter('create', 'Ayu', 4, password: '0092');
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Keluar ruang?'), findsOneWidget);
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      expect(wallet.cards, 1);
      await o.act('start');
      await t.pumpAndSettle();
      expect(wallet.cards, 0);
      await t.tap(find.byTooltip('Menu Utama'));
      await t.pumpAndSettle();
      expect(find.text('Yakin ingin keluar?'), findsOneWidget);
      await screenshot(t, 'konfirmasi-room');
      fixture.rolls = 1;
      fixture.closed = true;
      await o.refresh();
      await t.pumpAndSettle();
      expect(o.saved, isFalse);
      expect(o.room, isNull);
      expect(wallet.cards, 0);
      expect(find.textContaining('Permainan berakhir'), findsOneWidget);
      expect(find.text('Yakin ingin keluar?'), findsNothing);
      expect(find.byType(Game), findsNothing);
      expect(find.byTooltip('Gabung suara'), findsNothing);
      await screenshot(t, 'room-berakhir');
      await t.pump(const Duration(seconds: 35));
      expect(fixture.rolls, 1);
      expect(fixture.leaves, 0);
      await t.pumpWidget(const SizedBox());
    },
  );
  test('Pembuat keluar dari lobi tanpa membayar kartu', () async {
    final o = Online(_RoomFixture(), _NoSession(), automatic: false);
    addTearDown(o.dispose);
    int charges = 0;
    o.charge = (_) async {
      charges++;
      return true;
    };
    await o.enter('create', 'Ayu', 4, password: '0012');
    expect(o.hostPin, '0012');
    expect(await o.act('leave'), true);
    expect(o.hostPin, isNull);
    expect(charges, 0);
  });
  test('Tamu tidak membayar kartu, termasuk saat permintaan diulang', () async {
    final o = Online(_RoomFixture(), _NoSession(), automatic: false);
    addTearDown(o.dispose);
    int spent = 0;
    Future<bool> pay() async {
      spent++;
      return true;
    }

    for (final pair in [
      ('12345678', ''),
      ('12345678', '12345'),
      ('AB345678', '12'),
      ('12345677', '1'),
    ]) {
      await o.enter(
        'join',
        'Ayu',
        4,
        code: pair.$1,
        password: pair.$2,
        redeem: pay,
      );
      expect(o.room, isNull);
      expect(spent, 0);
    }
    await o.enter(
      'join',
      'Ayu',
      4,
      code: '12345678',
      password: '0012',
      redeem: pay,
    );
    expect(o.room?.code, '12345678');
    expect(o.hostPin, isNull);
    await o.enter(
      'join',
      'Ayu',
      4,
      code: '12345678',
      password: '0012',
      redeem: pay,
    );
    expect(spent, 0);
  });
  testWidgets('menu tanpa pertanyaan usia dan posisi tombol stabil', (t) async {
    final previous = ConsentInformation.instance;
    ConsentInformation.instance = _PendingConsent();
    addTearDown(() => ConsentInformation.instance = previous);
    final (ads, tex) = await setup(t, banner: 'demo');
    await t.pumpWidget(RepaintBoundary(key: shot, child: UlarTangga(ads, tex)));
    await loadImages(t);
    expect(find.text('Usia pemain'), findsNothing);
    expect(ads.sound.settings.db.containsKey('adult'), isFalse);
    final tools = t.getRect(find.text('Pengaturan'));
    expect(tools.bottom, lessThanOrEqualTo(844 - 104));
    await screenshot(t, 'menu-banner');
    expect(find.text('Toko'), findsOneWidget);
    expect(find.text('Misi'), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsNothing);
    await t.tap(find.text('Pengaturan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Misi').last);
    await t.pumpAndSettle();
    await screenshot(t, 'misi');
    await t.tap(find.byTooltip('Tutup').last);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Tutup'));
    await t.pumpAndSettle();
    expect(t.getRect(find.text('Pengaturan')), tools);
    await t.tap(find.text('Pengaturan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Toko').last);
    await t.pumpAndSettle();
    await screenshot(t, 'toko');
    for (final tab in ['Latar', 'Dadu']) {
      await t.tap(find.text(tab));
      await t.pumpAndSettle();
      await screenshot(t, 'toko-$tab');
    }
    await t.tap(find.byTooltip('Tutup').last);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Tutup'));
    await t.pumpAndSettle();
    final w = ads.sound.settings.wallet;
    for (int i = 0; i < 175; i++) {
      await w.finish(cpu: true);
    }
    for (int i = 1; i <= 3; i++) {
      expect(await w.use('b$i'), true);
      await t.pumpAndSettle();
      await screenshot(t, 'tema-$i');
    }
    await t.tap(find.bySemanticsLabel('Vs Komputer'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mulai baru'));
    await t.pumpAndSettle();
    expect(find.byType(PlayerCard), findsNWidgets(2));
    await screenshot(t, 'tema-main');

    await t.pumpWidget(const SizedBox());
  });
  for (final n in [2, 3, 4]) {
    testWidgets('Vs Komputer $n pemain, pilihan dan simpanan', (t) async {
      final (ads, tex) = await setup(t);
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      await t.tap(find.bySemanticsLabel('Vs Komputer'));
      await t.pumpAndSettle();
      await t.tap(find.text('$n'));
      await t.pumpAndSettle();
      expect(find.text('Kamu melawan ${n - 1} komputer'), findsOneWidget);
      if (n == 4) await screenshot(t, 'cpu-pilih');
      await t.tap(find.text('Mulai baru'));
      await t.pumpAndSettle();
      expect(ads.sound.settings.load(Mode.cpu)!.positions.length, n);
      final cards = t.widgetList<PlayerCard>(find.byType(PlayerCard));
      expect(cards.where((c) => c.cpu).length, n - 1);
      expect(cards.where((c) => c.onEmote != null).single.seat, 0);
      await screenshot(t, 'cpu-$n');
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets('Tiga komputer bergiliran lalu kendali kembali ke pemain', (
    t,
  ) async {
    final (ads, tex) = await setup(t);
    await gameScreen(
      t,
      ads,
      tex,
      MatchState([0, 0, 0, 0], turn: 1),
      mode: Mode.cpu,
      die: 2,
    );
    for (int i = 1; i <= 3; i++) {
      expectFacing(t, boardPaint, top: false);
      await t.pump(const Duration(milliseconds: 960));
      await t.pumpAndSettle();
      final state = ads.sound.settings.load(Mode.cpu)!;
      expect(state.last!.player, i);
      expect(state.turn, (i + 1) % 4);
    }
    expect(find.text('Lempar'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    tex.dispose();
    ads.dispose();
  });
  testWidgets('splash memuat judul dan indikator', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      const RepaintBoundary(
        key: shot,
        child: MaterialApp(debugShowCheckedModeBanner: false, home: Splash()),
      ),
    );
    final ctx = t.element(find.byType(Scaffold));
    await t.runAsync(
      () => precacheImage(
        AssetImage(imagePath('mainmenu/judul-ular-tangga')),
        ctx,
      ),
    );
    await t.pump(const Duration(milliseconds: 425));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.textContaining('Menyiapkan'), findsNothing);
    await screenshot(t, 'splash', settle: false);
    await t.pumpWidget(const SizedBox());
  });
  if (Platform.environment['SNAKES_DEMO'] == '1') {
    testWidgets('klip gerak dari kartu hingga bonus', (t) async {
      final (ads, tex) = await setup(t);
      await gameScreen(t, ads, tex, MatchState([20, 11, 10, 8]), die: 6);
      await loadImages(t);
      Directory('.work/klip').createSync(recursive: true);
      await t.pump(const Duration(seconds: 27));
      expect(find.text('3 dtk'), findsOneWidget);
      for (int i = 0; i < 240; i++) {
        await t.pump(const Duration(microseconds: 33333));
        await screenshot(t, '../klip/$i', settle: false);
      }
      expect(find.text('Dadu 6 - Main lagi!'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      tex.dispose();
      ads.dispose();
    });
  }
  testWidgets('pembaruan wajib saat Play menawarkan versi berikutnya', (
    t,
  ) async {
    final (ads, tex) = await setup(t);
    int next = 2;
    bool opened = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(UpdateGate.channel, (call) async {
      if (call.method == 'store') {
        opened = true;
        return true;
      }
      return next;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(UpdateGate.channel, null),
    );
    await t.pumpWidget(RepaintBoundary(key: shot, child: UlarTangga(ads, tex)));
    await loadImages(t);
    expect(find.text('Pembaruan wajib'), findsOneWidget);
    await screenshot(t, 'update');
    await t.tap(find.text('Perbarui sekarang'));
    expect(opened, true);
    next = 0;
    await t.tap(find.text('Periksa lagi'));
    await t.pumpAndSettle();
    expect(find.text('Pembaruan wajib'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('aset runtime tersedia dan seluruh gambar bisa didekode', (
    t,
  ) async {
    final entries =
        jsonDecode(File('tool/assets.json').readAsStringSync()) as Map;
    expect(entries.length, 109);
    expect(entries.containsKey('assets/audio/sfx/spin-tick.wav'), isTrue);
    await t.runAsync(() async {
      for (final key in entries.keys) {
        if (key.endsWith('roomcard.png') ||
            key.contains('Phoenix-Gerhana-dan-3-Latar/') &&
                !key.contains('/Latar/') ||
            key.endsWith('confetti-loop.webp') ||
            key.endsWith('.mp4') ||
            key.contains('/pawns/') ||
            key.contains('/avatars/') ||
            key.endsWith('efek-menang.mp3')) {
          continue;
        }
        final data = await rootBundle.load(key);
        expect(data.lengthInBytes, greaterThan(0));
        if (key.startsWith('assets/images/')) {
          final codec = await ui.instantiateImageCodec(
            Uint8List.sublistView(data),
          );
          final frame = await codec.getNextFrame();
          expect(frame.image.width, greaterThan(0));
          frame.image.dispose();
          codec.dispose();
        }
      }
    });
  });
  testWidgets(
    'usia anak tidak memicu iklan dan kegagalan konfigurasi online tidak mengunci menu',
    (t) async {
      final (ads, tex) = await setup(t, origin: 'http://invalid.test');
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      await t.tap(find.bySemanticsLabel('Main Online'));
      await t.pumpAndSettle();
      expect(find.text('Usia pemain'), findsNothing);
      expect(find.text('Izin suara Room Teman'), findsNothing);
      expect(ads.consented, false);
      expect(find.textContaining('belum dikonfigurasi'), findsOneWidget);
      await screenshot(t, 'tanpa-server');
      await t.tap(find.byTooltip('Tutup'));
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('Vs Komputer'));
      await t.pumpAndSettle();
      await t.tap(find.text('Mulai baru'));
      await t.pumpAndSettle();
      expect(find.byType(PlayerCard), findsNWidgets(2));
      await screenshot(t, 'komputer');
      expect(find.byType(MenuBanner), findsNothing);
    },
  );
  testWidgets(
    'menu offline, bantuan, suara, empat pemain, simpan dan kembali',
    (t) async {
      final (ads, tex) = await setup(t);
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      expect(find.bySemanticsLabel('Main Online'), findsOneWidget);
      expect(
        t.getCenter(find.bySemanticsLabel('Main Online')).dx,
        closeTo(195, 20),
      );
      await t.tap(find.bySemanticsLabel('Main Online'));
      await t.pumpAndSettle();
      expect(find.text('Buat Room'), findsOneWidget);
      await screenshot(t, 'buat-room');
      await t.tap(find.text('Join Room'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).at(1), '01a23456789');
      await t.enterText(find.byType(TextField).last, '1z2345');
      expect(
        t.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
        '01234567',
      );
      expect(
        t.widget<TextField>(find.byType(TextField).last).controller!.text,
        '1234',
      );
      await screenshot(t, 'join-room');
      await t.tap(find.byTooltip('Tutup'));
      await t.pumpAndSettle();
      expect(identical(tex.load(), tex.load()), isTrue);
      await screenshot(t, 'menu');
      expect(find.text('Menyusul'), findsNWidgets(2));
      for (final title in ['Rank', 'Turnamen']) {
        await t.tapAt(t.getCenter(find.text(title)));
        await t.pumpAndSettle();
        expect(find.bySemanticsLabel('Main Online'), findsOneWidget);
        expect(find.text('$title Rimba'), findsNothing);
      }
      await t.longPress(find.byKey(const ValueKey('ad-status')));
      await t.pumpAndSettle();
      expect(find.text('Status iklan'), findsOneWidget);
      await t.tap(find.text('Periksa lagi'));
      await t.pumpAndSettle();
      await screenshot(t, 'status-iklan');
      await t.tap(find.byTooltip('Tutup').last);
      await t.pumpAndSettle();
      expect(find.byType(MenuBanner), findsNothing);
      await t.tap(find.text('Pengaturan'));
      await t.pumpAndSettle();
      expect(find.text('Usia pemain'), findsNothing);
      expect(find.text('Izin suara Room Teman'), findsNothing);
      expect(find.textContaining('Lisensi'), findsNothing);
      final studio = find.text('Azurium Digital Studio');
      expect(studio, findsOneWidget);
      expect(t.getCenter(studio).dx, closeTo(195, 1));
      expect(find.text('Kebijakan privasi'), findsNothing);
      expect(
        find.ancestor(of: studio, matching: find.byType(TextButton)),
        findsNothing,
      );
      await screenshot(t, 'pengaturan');
      await t.tap(find.text('Cara bermain'));
      await t.pumpAndSettle();
      expect(find.text('Kebijakan privasi'), findsNothing);
      expect(find.text('Lisensi perangkat lunak'), findsNothing);
      await t.tap(find.text('Tutup'));
      await t.pumpAndSettle();
      expect(find.text('Gerak ringan'), findsNothing);
      expect(find.text('Selesai'), findsNothing);
      expect(find.text('Informasi'), findsNothing);
      final wallet = ads.sound.settings.wallet;
      final before = wallet.cards;
      await t.tap(find.text('Klaim'));
      await t.pumpAndSettle();
      expect(wallet.cards, before + 1);
      expect(find.text('Hadiah diklaim'), findsOneWidget);
      await screenshot(t, 'klaim');
      await t.tap(find.text('Keluar'));
      await t.pumpAndSettle();
      expect(find.text('Ya, keluar'), findsOneWidget);
      await screenshot(t, 'keluar');
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Tutup'));
      await t.pumpAndSettle();
      await t.tap(find.text('Bantuan'));
      await t.pumpAndSettle();
      expect(find.text('Cara bermain'), findsOneWidget);
      await screenshot(t, 'bantuan');
      await t.tap(find.text('Tutup'));
      await t.pumpAndSettle();
      await t.tap(find.text('Pengaturan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Efek suara'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Tutup'));
      await t.pumpAndSettle();
      expect(ads.sound.settings.effects, false);
      await t.tap(find.bySemanticsLabel('Satu HP'));
      await t.pumpAndSettle();
      await t.tap(find.text('4'));
      await t.pumpAndSettle();
      await screenshot(t, 'jumlah');
      await t.tap(find.text('Mulai baru'));
      await t.pumpAndSettle();
      expect(find.byType(PlayerCard), findsNWidgets(4));
      checkFourSeats(t);
      await screenshot(t, 'empat');
      await t.tap(find.byTooltip('Emote Pemain 4'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('tertawa').last);
      await t.pumpAndSettle();
      expect(
        t
            .widgetList<PlayerCard>(find.byType(PlayerCard))
            .singleWhere((c) => c.seat == 3)
            .emote,
        'tertawa',
      );
      final bubble = t.getRect(find.bySemanticsLabel('Pemain 4, tertawa'));
      final sender = t.getRect(
        find.byWidgetPredicate(
          (widget) => widget is PlayerCard && widget.seat == 3,
        ),
      );
      expect(bubble.top, greaterThanOrEqualTo(sender.bottom));
      await screenshot(t, 'reaksi');
      await t.tap(find.byTooltip('Emote Pemain 2'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('tertawa').last);
      await t.pumpAndSettle();
      final lower = t.getRect(
        find.byWidgetPredicate((w) => w is PlayerCard && w.seat == 1),
      );
      expect(
        t.getRect(find.bySemanticsLabel('Pemain 2, tertawa')).bottom,
        lessThanOrEqualTo(lower.top),
      );
      await screenshot(t, 'reaksi-atas');
      await t.pump(const Duration(seconds: 3));
      await t.tap(find.byTooltip('Emote Pemain 1'));
      await t.pumpAndSettle();
      await screenshot(t, 'emote');
      await t.tap(find.byTooltip('Tutup'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Pengaturan'));
      await t.pumpAndSettle();
      await screenshot(t, 'pengaturan-main');
      await t.tap(find.text('Reset permainan'));
      await t.pumpAndSettle();
      await screenshot(t, 'reset');
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Tutup'));
      await t.pumpAndSettle();
      for (final size in [
        const Size(320, 568),
        const Size(412, 915),
        const Size(768, 1024),
        const Size(844, 390),
        const Size(568, 320),
        const Size(1366, 768),
      ]) {
        t.view.physicalSize = size;
        t.view.padding = const FakeViewPadding(
          top: 24,
          bottom: 18,
          left: 6,
          right: 6,
        );
        t.platformDispatcher.textScaleFactorTestValue = 1.7;
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(
          t.getSize(find.byType(PlayerCard).first).height,
          greaterThan(48),
        );
        checkFourSeats(t);
        await screenshot(t, 'papan-${size.width.toInt()}');
      }
      t.view.resetPadding();
      t.platformDispatcher.clearTextScaleFactorTestValue();
      t.view.physicalSize = const Size(390, 844);
      await t.pumpAndSettle();
      await t.tap(find.text('Lempar'));
      await t.tap(find.text('Lempar'));
      await t.pump();
      expect(ads.sound.settings.load(Mode.local)?.rolls, 1);
      await t.pump(const Duration(milliseconds: 650));
      await screenshot(t, 'dadu', settle: false);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Menu Utama'));
      await t.pumpAndSettle();
      expect(find.textContaining('Lanjutkan'), findsOneWidget);
      await screenshot(t, 'lanjutkan');
      await t.tap(find.textContaining('Lanjutkan'));
      await t.pumpAndSettle();
      expect(ads.sound.settings.load(Mode.local)?.rolls, 1);
      expect(find.byType(MenuBanner), findsNothing);
    },
  );
  for (final count in [2, 3, 4]) {
    testWidgets(
      'Satu HP $count pemain menghadap pelempar sampai langkah berakhir',
      (t) async {
        final (ads, tex) = await setup(t);
        final initial = MatchState([9, 18, 36, 51].take(count).toList());
        await gameScreen(t, ads, tex, initial, die: 2);
        await loadImages(t);
        final pawns = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is PawnsPainter,
        );
        final center = t.getCenter(boardPaint);
        final size = t.getSize(boardPaint);
        final split = count == 2 ? 1 : 2;
        for (var i = 0; i < count; i++) {
          final top = i >= split;
          expect(t.getRect(boardPaint).width, closeTo(size.width, .01));
          final player = t
              .widgetList<PlayerCard>(find.byType(PlayerCard))
              .singleWhere((c) => c.onRoll != null);
          expect(player.seat, i);
          expectFacing(t, boardPaint, top: top);
          expectFacing(t, pawns, top: top);
          expectFacing(t, find.byKey(player.origin), top: top);
          expectFacing(t, find.text('Giliran Pemain ${i + 1}'), top: top);
          await screenshot(t, 'meja-$count-p${i + 1}');
          await t.tap(find.byKey(player.origin));
          await t.pump();
          await t.pump(const Duration(milliseconds: 500));
          final dieFinder = find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is CubePainter,
          );
          final die = t.widget<CustomPaint>(dieFinder).painter! as CubePainter;
          expect(die.fromTop, top);
          final offset = t.getTopLeft(dieFinder);
          expect(
            (die.origin() + offset - t.getCenter(find.byKey(player.origin)))
                .distance,
            lessThan(.01),
          );
          expect(
            (die.board().center + offset - center).distance,
            lessThan(.01),
          );
          expectFacing(t, boardPaint, top: top);
          await t.pump(const Duration(milliseconds: 1950));
          expectFacing(t, boardPaint, top: top);
          expectFacing(t, pawns, top: top);
          await t.pump(const Duration(milliseconds: 170));
          await t.pump(const Duration(milliseconds: 170));
          if (((i + 1) % count >= split) == top) {
            expectFacing(t, boardPaint, top: top);
          } else {
            expect((t.getCenter(boardPaint) - center).distance, lessThan(.01));
            expect(
              (t.getTopLeft(boardPaint).dx - t.getTopRight(boardPaint).dx)
                  .abs(),
              lessThan(8),
            );
          }
          await t.pumpAndSettle();
        }
        expectFacing(t, boardPaint, top: false);
        expect(ads.sound.settings.load(Mode.local)!.rolls, count);
        await t.pumpWidget(const SizedBox());
        tex.dispose();
        ads.dispose();
      },
    );
  }
  testWidgets('Satu HP melanjutkan sisi atas, bonus enam dan reset', (t) async {
    final (ads, tex) = await setup(t);
    await gameScreen(t, ads, tex, MatchState([1, 22], turn: 1), die: 6);
    await loadImages(t);
    expectFacing(t, boardPaint, top: true);
    await t.pump(const Duration(seconds: 30));
    await t.pumpAndSettle();
    expectFacing(t, boardPaint, top: true);
    expectFacing(t, find.text('Dadu 6 - Main lagi!'), top: true);
    final saved = ads.sound.settings.load(Mode.local)!;
    expect(saved.turn, 1);
    expect(saved.positions, [1, 28]);
    await t.pumpWidget(const SizedBox());
    await gameScreen(t, ads, tex, saved);
    expectFacing(t, boardPaint, top: true);
    await screenshot(t, 'meja-bonus');
    await t.tap(find.byTooltip('Pengaturan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reset permainan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reset'));
    await t.pumpAndSettle();
    expectFacing(t, boardPaint, top: false);
    await t.pumpWidget(const SizedBox());
    tex.dispose();
    ads.dispose();
  });
  testWidgets(
    'Satu HP menghadap pemain atas saat memilih dadu atau kemampuan',
    (t) async {
      final (ads, tex) = await setup(t);
      await ads.sound.settings.db.setBool('light', true);
      for (final variant in [Variant.twin, Variant.power]) {
        await gameScreen(
          t,
          ads,
          tex,
          MatchState([9, 18], variant: variant, turn: 1),
          die: 2,
        );
        await loadImages(t);
        expectFacing(t, boardPaint, top: true);
        await t.tap(find.text('Lempar'));
        await t.pumpAndSettle();
        expectFacing(
          t,
          find.text(variant == Variant.twin ? 'Dadu Kembar' : 'Power Up'),
          top: true,
        );
        await t.tap(
          variant == Variant.twin
              ? find.byTooltip('Pilih 2').first
              : find.text('Simpan kemampuan'),
        );
        await t.pumpAndSettle();
        expect(ads.sound.settings.load(Mode.local)!.positions, [9, 20]);
        expectFacing(t, boardPaint, top: false);
        await t.pumpWidget(const SizedBox());
      }
      tex.dispose();
      ads.dispose();
    },
  );
  testWidgets('keempat kartu tetap pada tempatnya saat berganti giliran', (
    t,
  ) async {
    final (ads, tex) = await setup(t);
    await gameScreen(t, ads, tex, MatchState([9, 18, 36, 51]), die: 2);
    await loadImages(t);
    for (final seat in [0, 1, 2, 3]) {
      checkFourSeats(t);
      final active = t
          .widgetList<PlayerCard>(find.byType(PlayerCard))
          .singleWhere((c) => c.onRoll != null);
      expect(active.seat, seat);
      await screenshot(t, 'giliran-${seat + 1}');
      await t.tap(find.byKey(active.origin));
      await t.pump();
      expect(
        t
            .widgetList<PlayerCard>(find.byType(PlayerCard))
            .any((c) => c.onRoll != null),
        isFalse,
      );
      await t.pumpAndSettle();
    }
    expect(ads.sound.settings.load(Mode.local)!.turn, 0);
    await t.pumpWidget(const SizedBox());
    await gameScreen(
      t,
      ads,
      tex,
      MatchState([37, 54, 67, 96], turn: 3),
      die: 4,
    );
    await t.tap(find.text('Lempar'));
    await t.pump();
    await t.pump(const Duration(seconds: 4));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 70)),
    );
    await t.pump(const Duration(milliseconds: 60));
    expect(find.text('Pemain 4 menang!'), findsOneWidget);
    expectFacing(t, find.text('Pemain 4 menang!'), top: true);
    checkFourSeats(t);
    await loadImages(t);
    await screenshot(t, 'menang-empat', settle: false);
    await t.pumpWidget(const SizedBox());
    tex.dispose();
    ads.dispose();
  });
  testWidgets(
    'online empat pemain mempertahankan kartu sendiri di kiri bawah',
    (t) async {
      final (ads, tex) = await setup(t);
      final fixture = _RoomFixture();
      final online = Online(fixture, _NoSession(), automatic: false);
      await t.pumpWidget(
        RepaintBoundary(key: shot, child: UlarTangga(ads, tex)),
      );
      await loadImages(t);
      Navigator.of(t.element(find.byType(Scaffold))).push(
        MaterialPageRoute<void>(
          builder: (_) => Lobby(ads, tex, createOnline: () => online),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Wajib punya 1 Room Card'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      await t.tap(find.text('Buat • 1 Room Card'));
      await t.pumpAndSettle();
      expect(online.room, isNull);
      await screenshot(t, 'room-locked');
      await t.tap(find.text('Join Room'));
      await t.pumpAndSettle();
      expect(find.text('Gabung'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
      await screenshot(t, 'gratis');
      await t.tap(find.text('Buat Room'));
      await t.pumpAndSettle();
      for (int i = 0; i < 5; i++) {
        await ads.sound.settings.wallet.watch(i);
      }
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
      await t.enterText(find.byType(TextField).first, 'Ayu');
      await t.tap(find.text('4'));
      await t.pumpAndSettle();
      await screenshot(t, 'online');
      await t.enterText(find.byType(TextField).last, '1234');
      await t.tap(find.text('Buat • 1 Room Card'));
      await t.pumpAndSettle();
      expect(ads.sound.settings.wallet.cards, 1);
      await t.tap(find.byTooltip('Lihat sandi'));
      await t.pumpAndSettle();
      expect(find.textContaining('1234').evaluate().length, 2);
      await screenshot(t, 'lobi');
      await t.tap(find.byTooltip('Sembunyikan sandi'));
      await t.pumpAndSettle();
      await t.tap(find.text('Mulai'));
      await t.pumpAndSettle();
      expect(ads.sound.settings.wallet.cards, 0);
      checkFourSeats(t, self: 2);
      expect(find.text('Ayu (Kamu)'), findsOneWidget);
      expect(find.text('Lempar'), findsOneWidget);
      expect(find.byTooltip('Gabung suara'), findsOneWidget);
      expectFacing(t, boardPaint, top: false);
      expect(
        t
            .widgetList<PlayerCard>(find.byType(PlayerCard))
            .singleWhere((card) => card.onEmote != null)
            .seat,
        2,
      );
      expect(find.text('30 dtk'), findsOneWidget);
      await screenshot(t, 'online-empat');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      int approvals = 0, requests = 0;
      messenger.setMockMethodCallHandler(Sound.channel, (call) async {
        if (call.method == 'approveVoice') {
          approvals++;
          return false;
        }
        if (call.method == 'requestMic') {
          requests++;
          return requests > 2;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(Sound.channel, null),
      );
      final settings = ads.sound.settings;
      await t.tap(find.byTooltip('Gabung suara'));
      await t.pumpAndSettle();
      await screenshot(t, 'akses-obrolan');
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      expect(requests, 0);
      expect(settings.voiceAccess, VoiceAccess.off);
      await t.tap(find.byTooltip('Gabung suara'));
      await t.pumpAndSettle();
      await t.tap(find.text('Hanya Room Teman'));
      await t.pumpAndSettle();
      await screenshot(t, 'verifikasi-suara');
      await t.enterText(find.byType(TextField), '31111990');
      await t.tap(find.text('Simpan akses'));
      await t.pumpAndSettle();
      expect(find.textContaining('Periksa tanggal'), findsOneWidget);
      await t.enterText(find.byType(TextField), '01011990');
      await t.tap(find.text('Simpan akses'));
      await t.pumpAndSettle();
      expect(requests, 0);
      expect(fixture.mic, isNull);
      expect(Settings(settings.db).voiceAccess, VoiceAccess.friends);
      for (final key in settings.db.getKeys()) {
        expect(settings.db.get(key).toString(), isNot(contains('01011990')));
      }
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      for (var i = 1; i <= 2; i++) {
        await t.tap(find.byTooltip('Gabung suara'));
        await t.pumpAndSettle();
        expect(find.text('Usia dalam tahun'), findsNothing);
        expect(find.text('Gabung suara?'), findsOneWidget);
        expect(find.textContaining('kunci layar'), findsNothing);
        expect(find.text('Tanggal lahir'), findsNothing);
        if (i == 1) await screenshot(t, 'gabung-suara');
        await t.tap(find.text('Gabung'));
        await t.pumpAndSettle();
        expect(ads.sound.settings.db.containsKey('roomVoice'), isFalse);
        expect(requests, i);
        expect(ads.sound.voice, isFalse);
      }
      expect(approvals, 0);
      messenger.setMockMethodCallHandler(
        const MethodChannel('FlutterWebRTC.Event'),
        (_) async => null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('FlutterWebRTC.Method'),
        (call) async {
          if (call.method == 'getUserMedia') {
            return {
              'streamId': 'suara',
              'audioTracks': [
                {
                  'id': 'track',
                  'label': 'mic',
                  'kind': 'audio',
                  'enabled': true,
                },
              ],
            };
          }
          return null;
        },
      );
      await t.tap(find.byTooltip('Gabung suara'));
      await t.pumpAndSettle();
      await t.tap(find.text('Gabung'));
      await t.pumpAndSettle();
      expect(fixture.mic, isNotNull);
      expect(ads.sound.voice, isTrue);
      expect(ads.sound.audible, isTrue);
      await screenshot(t, 'mic-aktif');
      await t.tap(find.byTooltip('Bisukan mikrofon'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Bisukan pemain'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Aktifkan mikrofon'), findsOneWidget);
      expect(find.byTooltip('Dengarkan pemain'), findsOneWidget);
      await screenshot(t, 'mic-bisu');
      await t.tap(find.byTooltip('Pengaturan'));
      await t.pumpAndSettle();
      await screenshot(t, 'kelola-suara');
      await t.tap(find.text('Kelola obrolan suara'));
      await t.pumpAndSettle();
      await screenshot(t, 'cabut-suara');
      await t.tap(find.text('Nonaktifkan obrolan'));
      await t.pumpAndSettle();
      expect(settings.voiceAccess, VoiceAccess.off);
      expect(ads.sound.voice, isFalse);
      expect(fixture.mic, isNull);
      await t.tap(find.byTooltip('Tutup').last);
      await t.pumpAndSettle();
      await settings.setVoiceAccess(VoiceAccess.all);
      expect(fixture.mic, isNull);
      await t.tap(find.byTooltip('Gabung suara'));
      await t.pumpAndSettle();
      await t.tap(find.text('Gabung'));
      await t.pumpAndSettle();
      expect(approvals, 0);
      expect(ads.sound.voice, isTrue);
      for (final size in [
        const Size(320, 568),
        const Size(568, 320),
        const Size(844, 390),
      ]) {
        t.view.physicalSize = size;
        t.view.padding = const FakeViewPadding(
          top: 24,
          bottom: 18,
          left: 6,
          right: 6,
        );
        await t.pumpAndSettle();
        expect(ads.sound.settings.wallet.cards, 0);
        checkFourSeats(t, self: 2);
        expect(t.takeException(), isNull);
      }
      await t.tap(find.byTooltip('Keluar suara'));
      await t.pumpAndSettle();
      expect(fixture.mic, isNull);
      expect(ads.sound.voice, isFalse);
      expect(find.byTooltip('Gabung suara'), findsOneWidget);
      await t.pump(const Duration(seconds: 30));
      await t.pumpAndSettle();
      expect(fixture.rolls, 1);
      expect(online.room!.game!.turn, 3);
      await t.pump(const Duration(seconds: 31));
      expect(fixture.rolls, 1);
      t.view.physicalSize = const Size(390, 844);
      t.view.padding = FakeViewPadding.zero;
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.public), findsNothing);
      await t.tap(find.byTooltip('Menu Utama'));
      await t.pumpAndSettle();
      expect(find.text('Yakin ingin keluar?'), findsOneWidget);
      expect(find.textContaining('12345678'), findsOneWidget);
      await screenshot(t, 'arena-keluar');
      await t.tap(find.text('Kembali'));
      await t.pumpAndSettle();
      expect(fixture.leaves, 0);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.tap(find.text('Keluar ruang'));
      await t.pumpAndSettle();
      expect(fixture.leaves, 1);
      expect(online.saved, isFalse);
      expect(ads.sound.settings.wallet.cards, 0);
      expect(find.bySemanticsLabel('Main Online'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('batas 30 detik, ketukan manual, jeda dan giliran berikutnya', (
    t,
  ) async {
    final (ads, tex) = await setup(t);
    await gameScreen(t, ads, tex, MatchState.start(4), die: 2);
    await loadImages(t);
    expect(find.text('30 dtk'), findsOneWidget);
    await t.pump(const Duration(seconds: 29));
    expect(find.text('1 dtk'), findsOneWidget);
    expect(ads.sound.settings.load(Mode.local), isNull);
    await t.pump(const Duration(seconds: 1));
    expect(ads.sound.settings.load(Mode.local)!.rolls, 1);
    expect(ads.policy.actions, 0);
    expect(find.text('Lempar'), findsNothing);
    await t.pumpAndSettle();
    expect(find.text('30 dtk'), findsOneWidget);
    await t.pump(const Duration(seconds: 29));
    await t.tap(find.text('Lempar'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(ads.sound.settings.load(Mode.local)!.rolls, 2);
    expect(ads.policy.actions, 1);
    await t.pump(const Duration(seconds: 10));
    await t.tap(find.byTooltip('Pengaturan'));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 40));
    await t.tap(find.byTooltip('Tutup'));
    await t.pumpAndSettle();
    expect(find.text('20 dtk'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(seconds: 35));
    expect(ads.sound.settings.load(Mode.local)!.rolls, 2);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 20));
    await t.pumpAndSettle();
    expect(ads.sound.settings.load(Mode.local)!.turn, 3);
    await t.pumpWidget(const SizedBox());
    tex.dispose();
    ads.dispose();
  });
  testWidgets('lempar otomatis angka enam memberi 30 detik baru', (t) async {
    final (ads, tex) = await setup(t);
    await gameScreen(t, ads, tex, MatchState.start(2), die: 6);
    await t.pump(const Duration(seconds: 30));
    await t.pumpAndSettle();
    expect(ads.sound.settings.load(Mode.local)!.turn, 0);
    expect(find.text('Dadu 6 - Main lagi!'), findsOneWidget);
    expect(find.text('30 dtk'), findsOneWidget);
    await t.pump(const Duration(seconds: 29));
    expect(ads.sound.settings.load(Mode.local)!.rolls, 1);
    await t.pump(const Duration(seconds: 1));
    expect(ads.sound.settings.load(Mode.local)!.rolls, 2);
    await t.pumpWidget(const SizedBox());
    tex.dispose();
    ads.dispose();
  });
  testWidgets('dua dan tiga pemain serta bonus empat pemain', (t) async {
    final (ads, tex) = await setup(t);
    for (final n in [2, 3, 4]) {
      await gameScreen(t, ads, tex, MatchState.start(n), die: 6);
      await loadImages(t);
      expect(find.byType(PlayerCard), findsNWidgets(n));
      if (n < 4) {
        final b = t.getCenter(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is BoardPainter,
          ),
        );
        for (final c in t.widgetList<PlayerCard>(find.byType(PlayerCard))) {
          expect(t.getCenter(find.byWidget(c)).dy < b.dy, c.seat == n - 1);
        }
        await screenshot(t, n == 2 ? 'dua' : 'tiga');
      } else {
        await t.tap(find.text('Lempar'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 1710));
        await screenshot(t, 'enam', settle: false);
        await t.pumpAndSettle();
        checkFourSeats(t);
        expect(find.text('Dadu 6 - Main lagi!'), findsOneWidget);
        await screenshot(t, 'bonus');
      }
      await t.pumpWidget(const SizedBox());
    }
    tex.dispose();
    ads.dispose();
  });
  testWidgets(
    'pantulan, bonus, CPU otomatis setelah resume dan penyimpanan terpisah',
    (t) async {
      final (ads, tex) = await setup(t);
      await gameScreen(t, ads, tex, MatchState([96, 0]), die: 6);
      await t.tap(find.text('Lempar'));
      await t.pumpAndSettle();
      expect(find.text('Dadu 6 - Main lagi!'), findsOneWidget);
      expect(ads.sound.settings.load(Mode.local)!.positions.first, 98);
      await t.pumpWidget(const SizedBox());
      await gameScreen(
        t,
        ads,
        tex,
        MatchState([0, 96], turn: 1),
        mode: Mode.cpu,
        die: 5,
      );
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump(const Duration(seconds: 2));
      expect(ads.sound.settings.load(Mode.cpu), isNull);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump(const Duration(milliseconds: 960));
      await t.pumpAndSettle();
      expect(ads.sound.settings.load(Mode.cpu)!.positions.last, 81);
      expect(ads.sound.settings.load(Mode.local)!.positions.first, 98);
      await t.pump(const Duration(seconds: 3));
      await t.pumpWidget(const SizedBox());
      tex.dispose();
      ads.dispose();
    },
  );
  testWidgets('menang setelah gerak akhir, lalu main lagi tanpa iklan', (
    t,
  ) async {
    final (ads, tex) = await setup(t);
    await gameScreen(t, ads, tex, MatchState([96, 0]), die: 4);
    await loadImages(t);
    await t.tap(find.text('Lempar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1460));
    expect(find.text('Main Lagi'), findsNothing);
    await t.pump();
    await t.pump(const Duration(seconds: 4));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 70)),
    );
    await t.pump(const Duration(milliseconds: 60));
    expect(find.text('Pemain 1 menang!'), findsOneWidget);
    await loadImages(t);
    await screenshot(t, 'menang', settle: false);
    await t.tap(find.text('Main Lagi'));
    await t.pumpAndSettle();
    expect(ads.sound.settings.load(Mode.local)!.rolls, 0);
    expect(find.text('Lempar'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    tex.dispose();
    ads.dispose();
  });
}
