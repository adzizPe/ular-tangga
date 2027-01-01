import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ular_tangga/core/assets/art.dart';
import 'package:ular_tangga/game/models/match_state.dart';
import 'package:ular_tangga/main.dart';
import 'package:ular_tangga/screens/gameplay/game.dart';
import 'package:ular_tangga/services/storage/settings.dart';
import '../test/widgets/app_test.dart' as fixture;

Future<void> frame(WidgetTester t, {String? name, Process? encoder}) async {
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byKey(fixture.shot),
  );
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: name == null ? 2 : 3);
    final data = await image.toByteData(
      format: name == null
          ? ui.ImageByteFormat.rawRgba
          : ui.ImageByteFormat.png,
    );
    image.dispose();
    final bytes = data!.buffer.asUint8List();
    if (name != null) {
      await File('.work/play/$name.png').writeAsBytes(bytes);
    } else {
      encoder!.stdin.add(bytes);
      await encoder.stdin.flush();
    }
  });
}

Future<void> warm(WidgetTester t) async {
  final ctx = t.element(find.byType(Scaffold).first);
  await t.runAsync(
    () => Future.wait([
      precacheImage(const ResizeImage(AssetImage(sheet), width: 384), ctx),
      for (final e in emotes)
        precacheImage(
          ResizeImage(AssetImage(imagePath('emoji/emote-$e')), width: 160),
          ctx,
        ),
      for (int i = 1; i <= 6; i++)
        precacheImage(
          ResizeImage(AssetImage(imagePath('dice/dadu-$i')), width: 96),
          ctx,
        ),
    ]),
  );
  await fixture.loadImages(t);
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

  setUpAll(() => Directory('.work/play').create(recursive: true));
  testWidgets('Menu dan kalender', (t) async {
    final (ads, tex) = await fixture.setup(t, attended: 13);
    t.view.physicalSize = const Size(360, 640);
    await t.pumpWidget(
      RepaintBoundary(key: fixture.shot, child: UlarTangga(ads, tex)),
    );
    await warm(t);
    await frame(t, name: '07-kalender');
    await t.tap(find.byTooltip('Tutup'));
    await t.pumpAndSettle();
    await frame(t, name: '06-menu');
  });
  testWidgets('Papan dan hasil', (t) async {
    final (ads, tex) = await fixture.setup(t);
    t.view.physicalSize = const Size(360, 640);
    await fixture.gameScreen(t, ads, tex, MatchState([7, 61, 35, 96]), die: 6);
    await warm(t);
    await frame(t, name: '01-empat-pemain');
    await t.tap(find.text('Lempar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1710));
    await frame(t, name: '02-lempar-dadu');
    await t.pumpAndSettle();
    expect(find.text('Dadu 6 - Main lagi!'), findsOneWidget);
    await frame(t, name: '03-main-lagi');
    await t.pumpWidget(const SizedBox());
    await fixture.gameScreen(t, ads, tex, MatchState([47, 55]), mode: Mode.cpu);
    await t.pumpAndSettle();
    await frame(t, name: '04-komputer');
    await t.pumpWidget(const SizedBox());
    await fixture.gameScreen(t, ads, tex, MatchState([25, 46, 72]), die: 3);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Emote Pemain 2'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('tertawa'));
    await t.pumpAndSettle();
    await frame(t, name: '05-emote');
    await t.pumpWidget(const SizedBox());
    await fixture.gameScreen(
      t,
      ads,
      tex,
      MatchState([48, 52, 38, 96], turn: 3),
      die: 4,
    );
    await t.tap(find.text('Lempar'));
    await t.pump();
    await t.pump(const Duration(seconds: 4));
    for (int i = 0; i < 14; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(find.text('Pemain 4 menang!'), findsOneWidget);
    await frame(t, name: '08-kemenangan');
    await t.pumpWidget(const SizedBox());
    tex.dispose();
    ads.dispose();
  });
  for (final table in [false, true]) {
    testWidgets(
      table ? 'Video Satu HP berhadapan' : 'Video permainan',
      (t) async {
        final (ads, tex) = await fixture.setup(t);
        t.view.physicalSize = table
            ? const Size(390, 844)
            : const Size(960, 540);
        final dice = (table ? [2, 2, 2] : [6, 2, 4, 3, 4]).iterator;
        final throwsAt = table ? [24, 138, 252] : [30, 240, 390, 570, 720];
        await t.pumpWidget(
          RepaintBoundary(
            key: fixture.shot,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                brightness: Brightness.dark,
                fontFamily: 'Fredoka',
              ),
              home: Game(
                ads: ads,
                textures: tex,
                mode: Mode.local,
                initial: table
                    ? MatchState([9, 18, 36, 51], turn: 1)
                    : MatchState([7, 61, 35, 96]),
                die: () {
                  expect(dice.moveNext(), isTrue);
                  return dice.current;
                },
              ),
            ),
          ),
        );
        await warm(t);
        final encoder = (await t.runAsync(() async {
          final p = await Process.start('ffmpeg', [
            '-y',
            '-v',
            'error',
            '-f',
            'rawvideo',
            '-pixel_format',
            'rgba',
            '-video_size',
            table ? '780x1688' : '1920x1080',
            '-framerate',
            '30',
            '-i',
            'pipe:0',
            '-an',
            '-pix_fmt',
            'yuv420p',
            '-c:v',
            'libx264',
            '-threads',
            '3',
            '-preset',
            'veryfast',
            '-crf',
            '15',
            '-movflags',
            '+faststart',
            table ? '.work/play/satu-hp.mp4' : '.work/play/game-hd.mp4',
          ]);
          p.stderr.listen(stderr.add);
          return p;
        }))!;
        try {
          for (var n = 0; n < (table ? 375 : 930); n++) {
            if (throwsAt.contains(n)) {
              await t.tap(find.text('Lempar'));
              await t.pump();
            }
            if (!table && n == 182) {
              await t.tap(find.byTooltip('Emote Pemain 1'));
            }
            if (!table && n == 215) await t.tap(find.byTooltip('keren'));
            await t.pump(Duration(microseconds: n % 3 == 2 ? 33334 : 33333));
            await frame(t, encoder: encoder);
          }
          expect(
            find.text(table ? 'Giliran Pemain 1' : 'Pemain 4 menang!'),
            findsOneWidget,
          );
        } finally {
          final code = await t.runAsync(() async {
            await encoder.stdin.close();
            return encoder.exitCode;
          });
          expect(code, 0);
          await t.pumpWidget(const SizedBox());
          tex.dispose();
          ads.dispose();
        }
      },
      timeout: const Timeout(Duration(minutes: 8)),
    );
  }
}
