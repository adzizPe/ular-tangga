import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const emotes = [
  'keren',
  'kesal',
  'sedih',
  'semangat',
  'senang',
  'tertawa',
  'bingung',
  'kaget',
];
const animals = ['Serigala', 'Rubah', 'Harimau', 'Buaya'];
const sheet = 'assets/images/karakter.png';
const trophy = 'assets/images/Piala.png';
const confetti = 'assets/images/piala-confetti.webp';

Widget avatar(int seat, double size) => SizedBox.square(
  dimension: size,
  child: ClipRect(
    child: OverflowBox(
      alignment: Alignment(seat.isEven ? -1 : 1, seat < 2 ? -1 : 1),
      maxWidth: size * 2,
      maxHeight: size * 2,
      child: Image.asset(
        sheet,
        cacheWidth: 384,
        width: size * 2,
        height: size * 2,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      ),
    ),
  ),
);

Future<void> warmArt(BuildContext context) async {
  await Future.wait([
    for (final name in [
      'backgrounds/latar-permainan',
      'mainmenu/judul-ular-tangga',
      'mainmenu/ilustrasi-menu',
      'buttons/tombol-komputer-gaya-ukir',
      'buttons/tombol-satu-hp-gaya-ukir',
      'buttons/tombol-online-gaya-ukir',
      for (final name in ['bantuan', 'pengaturan', 'suara-aktif', 'suara-mati'])
        'icons/tombol-$name',
      for (final mode in ['komputer', 'satu-hp', 'online'])
        'buttons/tombol-$mode-gaya-ukir-tekan',
    ])
      precacheImage(AssetImage(imagePath(name)), context),
  ]);
}

String imagePath(String name) =>
    'assets/images/$name.${name.startsWith('popup/') ? 'png' : 'webp'}';
Image art(
  String name, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.contain,
  String? label,
}) => Image.asset(
  imagePath(name),
  cacheWidth: name.startsWith('emoji/')
      ? 160
      : name.startsWith('dice/')
      ? 96
      : null,
  width: width,
  height: height,
  fit: fit,
  semanticLabel: label,
  excludeFromSemantics: label == null,
  gaplessPlayback: true,
);

class Textures {
  final _images = <String, ui.Image>{};
  ui.Image operator [](String key) => _images[key]!;
  bool _disposed = false;
  bool _ready = false;
  bool get ready => !_disposed && _ready;
  Future<void>? _loading;
  Future<void> load() => _loading ??= _decode();
  Future<void> _decode() async {
    try {
      await Future.wait(
        [
          'board/papan-ular-tangga-1-100',
          'snakes/ular-ungu',
          'snakes/ular-merah',
          'ladders/tangga-kayu',
          sheet,
          for (int i = 1; i <= 6; i++) 'dice/dadu-$i',
        ].map((key) async {
          if (_images.containsKey(key) || _disposed) return;
          final data = await rootBundle.load(
            key == sheet ? key : imagePath(key),
          );
          final codec = await ui.instantiateImageCodec(
            Uint8List.sublistView(data),
            targetWidth: key == sheet
                ? 384
                : key.startsWith("dice/")
                ? 128
                : null,
          );
          try {
            final image = (await codec.getNextFrame()).image;
            if (_disposed) {
              image.dispose();
            } else {
              _images[key] = image;
            }
          } finally {
            codec.dispose();
          }
        }),
      );
      _ready = true;
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  void dispose() {
    _disposed = true;
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
  }
}
