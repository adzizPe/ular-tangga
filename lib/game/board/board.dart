import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/assets/art.dart';
import '../controllers/turn.dart';
import '../models/match_state.dart';
import '../rules/board_map.dart';

const _inset = 122.0, _unit = 78.0;
Offset point(int number, [int limit = 100]) {
  if (limit == 36 && number > 0) {
    final row = (number - 1) ~/ 6, col = (number - 1) % 6;
    return Offset(
      187 + 130.0 * (row.isEven ? col : 5 - col),
      837 - 130.0 * row,
    );
  }
  if (number == 0) return const Offset(130, 970);
  final c = cell(number);
  return Offset(_inset + (c.x + .5) * _unit, _inset + (c.y + .5) * _unit);
}

/// Jangkar dalam piksel pada ekspor asli 768×768 dan 192×704.
class LinkArt {
  LinkArt(int start, [Map<int, int> map = jumps, int limit = 100])
    : first = point(start, limit),
      end = point(map[start]!, limit),
      ladder = map[start]! > start,
      red = snakes.keys.toList().indexOf(start).isOdd;
  final Offset first, end;
  final bool ladder, red;
  Offset get a => ladder ? const Offset(384, 721) : const Offset(94, 61);
  Offset get b => ladder ? const Offset(384, 46) : Offset(red ? 103 : 43, 676);
  double get scale => (end - first).distance / (b - a).distance;
  double get angle => (end - first).direction - (b - a).direction;
  String get image => ladder
      ? 'ladders/tangga-kayu'
      : red
      ? 'snakes/ular-merah'
      : 'snakes/ular-ungu';

  Offset at(double t) {
    if (ladder) return Offset.lerp(first, end, t)!;
    const purple = [94.0, 103, 147, 120, 65, 42, 72, 125, 147, 118, 62, 43];
    const scarlet = [94.0, 108, 123, 71, 55, 109, 136, 82, 59, 108, 135, 103];
    final x = red ? scarlet : purple;
    final pos = t * (x.length - 1), i = pos.floor().clamp(0, x.length - 2);
    final d = Offset(ui.lerpDouble(x[i], x[i + 1], pos - i)!, 61 + 615 * t) - a;
    return first +
        Offset.fromDirection(d.direction + angle, d.distance * scale);
  }
}

void _image(Canvas canvas, ui.Image image, Rect dest) {
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    dest,
    Paint()..filterQuality = FilterQuality.medium,
  );
}

const pineBoard = Color(0xff153828);

class BoardPainter extends CustomPainter {
  BoardPainter(this.textures, [this.game]);
  final MatchState? game;
  final Textures textures;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1024);
    _image(
      canvas,
      textures['board/papan-ular-tangga-1-100'],
      const Rect.fromLTWH(0, 0, 1024, 1024),
    );
    canvas.clipRect(const Rect.fromLTWH(122, 122, 780, 780));
    final limit = game?.limit ?? 100, map = game?.board ?? jumps;
    if (limit == 36) {
      canvas.drawColor(pineBoard, BlendMode.src);
      for (int i = 1; i <= 36; i++) {
        final pos = point(i, 36);
        final rect = Rect.fromCenter(center: pos, width: 126, height: 126);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(10)),
          Paint()
            ..color = i.isOdd
                ? const Color(0xffffdfa6)
                : const Color(0xffa4d6bf),
        );
        final tp = TextPainter(
          text: TextSpan(
            text: '$i',
            style: const TextStyle(
              fontFamily: 'Lilita',
              fontSize: 34,
              color: pineBoard,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, rect.topLeft + const Offset(5, 0));
        tp.dispose();
      }
    }
    for (final start in map.keys) {
      if (game?.variant == Variant.survival && map[start] == start - 4) {
        canvas.drawCircle(
          point(start),
          32,
          Paint()..color = const Color(0xddcc322a),
        );
        canvas.drawCircle(
          point(start),
          23,
          Paint()
            ..color = const Color(0xffffba49)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5,
        );
        continue;
      }
      final link = LinkArt(start, map, limit);
      canvas.save();
      canvas.translate(link.first.dx, link.first.dy);
      canvas.rotate(link.angle);
      canvas.scale(link.scale);
      canvas.translate(-link.a.dx, -link.a.dy);
      final img = textures[link.image];
      _image(
        canvas,
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BoardPainter old) =>
      old.textures != textures ||
      old.game?.variant != game?.variant ||
      old.game?.chapter != game?.chapter ||
      game?.variant == Variant.survival && old.game?.rolls != game?.rolls;
}

class PawnsPainter extends CustomPainter {
  PawnsPainter(
    this.textures,
    this.game,
    this.seats,
    this.timeline,
    this.progress, [
    this.trail = -1,
    this.characters,
  ]) : super(repaint: progress);
  final Textures textures;
  final MatchState game;
  final int trail;
  final List<int>? characters;
  Offset _pos(int n) => point(n, game.limit);
  final List<int> seats;
  final TurnTimeline? timeline;
  final Animation<double> progress;

  Offset _moving(TurnTimeline line) {
    final ms = (progress.value * line.duration).round();
    final m = line.move;
    if (ms < line.flight) return _pos(m.from);
    if (ms >= line.duration) return _pos(m.to);
    if (ms >= line.endWalk) {
      if (line.light) return _pos(m.to);
      return LinkArt(m.landing, m.board, m.limit).at(
        Curves.easeInOut.transform(
          (ms - line.endWalk) / (line.duration - line.endWalk),
        ),
      );
    }
    final elapsed = ms - line.flight, i = elapsed ~/ line.step;
    final t = ((elapsed % line.step) / 278).clamp(0.0, 1.0);
    final from = _pos(i == 0 ? m.from : m.path[i - 1]), to = _pos(m.path[i]);
    return line.light
        ? to
        : Offset.lerp(from, to, Curves.easeInOut.transform(t))! -
              Offset(0, math.sin(t * math.pi) * 22);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1024);
    for (final i in seats) {
      final line = timeline;
      final moving = line != null && line.move.player == i;
      final n = game.positions[i];
      if (!moving && n == 0 ||
          moving &&
              line.move.from == 0 &&
              progress.value * line.duration < line.flight) {
        continue;
      }
      final shared =
          !moving &&
          seats.any(
            (s) => s != i && line?.move.player != s && game.positions[s] == n,
          );
      final pos =
          (moving ? _moving(line) : _pos(n)) +
          (shared
              ? Offset(i.isEven ? -18 : 18, i < 2 ? -18 : 18)
              : Offset.zero);
      final w = (shared ? 37.0 : 69.0) * (game.limit == 36 ? 1.4 : 1);
      if (moving && i == trail) {
        for (int j = 1; j <= 5; j++) {
          canvas.drawCircle(
            pos +
                Offset.fromDirection(
                  progress.value * 12 + j * 1.26,
                  35.0 + j * 3,
                ),
            6,
            Paint()..color = const Color(0xffffdf43),
          );
        }
      }
      final img = textures[sheet];
      final half = img.width / 2;
      final animal = characters?[i] ?? i;
      canvas.drawCircle(pos, w * .47, Paint()..color = const Color(0xbb092c21));
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(animal % 2 * half, (animal ~/ 2) * half, half, half),
        Rect.fromCenter(center: pos, width: w, height: w),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PawnsPainter old) =>
      old.game != game || old.timeline != timeline || old.seats != seats;
}
