import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/assets/art.dart';
import '../controllers/turn.dart';
import '../models/match_state.dart';
import '../rules/board_map.dart';

const _inset = 122.0, _unit = 78.0;
Offset point(int number) {
  if (number == 0) return const Offset(130, 970);
  final c = cell(number);
  return Offset(_inset + (c.x + .5) * _unit, _inset + (c.y + .5) * _unit);
}

/// Jangkar dalam piksel pada ekspor asli 768×768 dan 192×704.
class LinkArt {
  LinkArt(int start)
    : first = point(start),
      end = point(jumps[start]!),
      ladder = ladders.containsKey(start),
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

class BoardPainter extends CustomPainter {
  BoardPainter(this.textures);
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
    for (final start in jumps.keys) {
      final link = LinkArt(start);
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
  bool shouldRepaint(BoardPainter old) => old.textures != textures;
}

class PawnsPainter extends CustomPainter {
  PawnsPainter(
    this.textures,
    this.game,
    this.seats,
    this.timeline,
    this.progress,
  ) : super(repaint: progress);
  final Textures textures;
  final MatchState game;
  final List<int> seats;
  final TurnTimeline? timeline;
  final Animation<double> progress;

  Offset _moving(TurnTimeline line) {
    final ms = (progress.value * line.duration).round();
    final m = line.move;
    if (ms < line.flight) return point(m.from);
    if (ms >= line.duration) return point(m.to);
    if (ms >= line.endWalk) {
      if (line.light) return point(m.to);
      return LinkArt(m.landing).at(
        Curves.easeInOut.transform(
          (ms - line.endWalk) / (line.duration - line.endWalk),
        ),
      );
    }
    final elapsed = ms - line.flight, i = elapsed ~/ line.step;
    final t = ((elapsed % line.step) / (line.online ? 145 : 278)).clamp(
      0.0,
      1.0,
    );
    final from = point(i == 0 ? m.from : m.path[i - 1]), to = point(m.path[i]);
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
          (moving ? _moving(line) : point(n)) +
          (shared
              ? Offset(i.isEven ? -18 : 18, i < 2 ? -18 : 18)
              : Offset.zero);
      final w = shared ? 37.0 : 69.0;
      final img = textures[sheet];
      final half = img.width / 2;
      canvas.drawCircle(pos, w * .47, Paint()..color = const Color(0xbb092c21));
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(i % 2 * half, (i ~/ 2) * half, half, half),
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
