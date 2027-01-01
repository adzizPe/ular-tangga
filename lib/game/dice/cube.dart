import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/assets/art.dart';
import '../controllers/turn.dart';

Matrix4 faceRotation(int face) => switch (face) {
  1 => Matrix4.identity(),
  2 => Matrix4.rotationX(-pi / 2),
  3 => Matrix4.rotationY(pi / 2),
  4 => Matrix4.rotationY(-pi / 2),
  5 => Matrix4.rotationX(pi / 2),
  6 => Matrix4.rotationY(pi),
  _ => throw RangeError.value(face),
};

final _faces = [for (var i = 1; i <= 6; i++) faceRotation(i)];
final _inverse = _faces.map(Matrix4.inverted).toList(growable: false);

Matrix4 rotation(int result, double t) {
  final rest = pow(1 - t, 1.55).toDouble();
  return Matrix4.identity()
    ..rotateZ(rest * pi * 1.3)
    ..rotateX(-.13 + rest * pi * 4)
    ..rotateY(rest * pi * 5)
    ..multiply(_inverse[result - 1]);
}

double lift(double t) {
  const times = [0.0, 900 / 1900, 1240 / 1900, 1450 / 1900, 1580 / 1900, 1.0];
  const heights = [1.0, .34, .12, .047, 0.0];
  for (int i = 0; i < heights.length; i++) {
    if (t <= times[i + 1]) {
      final x = (t - times[i]) / (times[i + 1] - times[i]);
      return 4 * x * (1 - x) * heights[i];
    }
  }
  return 0;
}

class CubePainter extends CustomPainter {
  CubePainter(
    this.textures,
    this.line,
    this.progress,
    this.origin,
    this.board,
    this.destination, {
    this.skin = 0,
    this.aura = false,
    this.fromTop = false,
  }) : super(repaint: progress);
  final int skin;
  final bool aura, fromTop;
  final Textures textures;
  final TurnTimeline line;
  final Animation<double> progress;
  final Offset Function() origin;
  final Rect Function() board;
  final Offset destination;
  @override
  void paint(Canvas canvas, Size size) {
    if (progress.value * line.duration > line.flight) return;
    final area = board();
    if (area.isEmpty) return;
    final t = (progress.value * line.duration / line.flight).clamp(0.0, 1.0);
    final to =
        area.topLeft +
        Offset(area.width * destination.dx, area.height * destination.dy);
    final travel = Curves.easeOutCubic.transform((t * 1.23).clamp(0, 1));
    final ground = line.light ? to : Offset.lerp(origin(), to, travel)!;
    final h = line.light ? 0.0 : lift(t);
    final side = (area.width * .064).clamp(18.0, 36.0) * (1 + h * .14);
    canvas.save();
    canvas.translate(ground.dx, ground.dy);
    if (fromTop) canvas.rotate(pi);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(2, side * .39),
        width: side * (1.45 + h),
        height: side * .65,
      ),
      Paint()..color = Colors.black.withValues(alpha: .48 - h * .28),
    );
    canvas.translate(0, -area.height * .14 * h);
    if (aura) {
      final radius = area.width * .15;
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xffffd933), Color(0x00ffc430)],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
      );
    }
    final rot = rotation(
      line.move.die,
      line.light ? 1 : (t * 1.22).clamp(0, 1),
    );
    final camera = side * 7;
    for (int face = 1; face <= 6; face++) {
      final matrix = rot * _faces[face - 1];
      final normalZ = matrix.storage[10];
      if (normalZ * camera <= side / 2) continue;
      final projection = Matrix4.identity()
        ..setEntry(3, 2, -1 / camera)
        ..multiply(matrix)
        ..translateByDouble(0, 0, side / 2, 1);
      canvas.save();
      canvas.transform(projection.storage);
      final bounds = Rect.fromCenter(
        center: Offset.zero,
        width: side + .3,
        height: side + .3,
      );
      canvas.drawRect(bounds, Paint()..color = const Color(0xffd7ae65));
      canvas.drawImageRect(
        textures[skin == 0 ? 'dice/dadu-$face' : 'store/d$skin-$face'],
        const Rect.fromLTWH(0, 0, 128, 128),
        bounds,
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.drawRect(
        bounds,
        Paint()
          ..color = Colors.black.withValues(
            alpha: (1 - normalZ).clamp(0, 1) * .28,
          ),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CubePainter old) =>
      old.line != line || old.skin != skin || old.fromTop != fromTop;
}
