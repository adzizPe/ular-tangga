import 'package:flutter/material.dart';
import '../services/audio/sound.dart';
import '../core/assets/art.dart';

const cream = Color(0xfffff0c8),
    gold = Color(0xffefc677),
    pine = Color(0xff0c2e28);
const titleStyle = TextStyle(
  fontFamily: 'Lilita',
  fontSize: 30,
  fontWeight: FontWeight.normal,
  color: cream,
  height: 1.12,
);
const strong = TextStyle(
  fontFamily: "Fredoka",
  fontWeight: FontWeight.w600,
  color: cream,
);
const numberStyle = TextStyle(
  fontFamily: 'Lilita',
  fontSize: 21,
  fontWeight: FontWeight.normal,
  color: cream,
);
const gap = SizedBox(height: 10);

class Jungle extends StatelessWidget {
  const Jungle(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: pine,
    body: Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: art('backgrounds/latar-permainan', fit: BoxFit.cover),
        ),
        SafeArea(child: child),
      ],
    ),
  );
}

Widget frame(String name, Widget child) {
  final panel = name == 'panel-kotak', card = name == 'kartu-status';
  final colors = switch (name) {
    'tombol-peringatan' => const [Color(0xffb84732), Color(0xff6e2117)],
    'tombol-utama' ||
    'pilihan-terpilih' => const [Color(0xff459553), Color(0xff165339)],
    'tombol-sekunder' ||
    'input-fokus' => const [Color(0xff26717a), Color(0xff103c4b)],
    'kartu-status' || 'panel-kotak' => const [
      Color(0xff21574a),
      Color(0xff0c342c),
      Color(0xff07271f),
    ],
    _ => const [Color(0xff133d34), Color(0xff092821)],
  };
  return CustomPaint(
    foregroundPainter: _Inlay(panel, card),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(panel ? 25 : 14),
        border: Border.all(
          color: card ? const Color(0xff799164) : gold,
          width: panel ? 2 : 1,
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x80051914), offset: Offset(0, 3)),
        ],
      ),
      child: child,
    ),
  );
}

class _Inlay extends CustomPainter {
  const _Inlay(this.panel, this.card);
  final bool panel, card;
  @override
  void paint(Canvas c, Size s) {
    if (panel) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & s).deflate(6),
          const Radius.circular(20),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xff968555),
      );
    }
    final leaf = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(7, -6, 16, 0)
      ..quadraticBezierTo(9, 6, 0, 0);
    for (final right in [false, true]) {
      c.save();
      c.translate(right ? s.width : 0, right ? s.height : 0);
      if (right) c.rotate(3.14159265);
      final scale = panel
          ? 1.45
          : card
          ? .65
          : .48;
      c.scale(scale);
      c.translate(5, 5);
      for (final angle in [-.19, .78, .98]) {
        c.rotate(angle);
        c.drawPath(
          leaf,
          Paint()
            ..color = angle < 0
                ? const Color(0xff9ac34a)
                : const Color(0xff568936),
        );
        c.drawPath(
          leaf,
          Paint()
            ..color = gold
            ..style = PaintingStyle.stroke
            ..strokeWidth = .85,
        );
        c.drawLine(
          Offset.zero,
          const Offset(11, 0),
          Paint()..color = const Color(0xff37572b),
        );
      }
      c.drawCircle(Offset.zero, 3.2, Paint()..color = gold);
      c.drawCircle(const Offset(-.6, -.6), 1.3, Paint()..color = cream);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Inlay old) => old.panel != panel || old.card != card;
}

class SoundScope extends InheritedWidget {
  const SoundScope(this.sound, {required super.child, super.key});
  final Sound sound;
  @override
  bool updateShouldNotify(SoundScope oldWidget) => oldWidget.sound != sound;
}

class Press extends StatefulWidget {
  const Press({required this.child, this.enabled = true, super.key});
  final Widget child;
  final bool enabled;
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    lowerBound: -.15,
    value: 0,
    vsync: this,
    duration: const Duration(milliseconds: 50),
  );
  late final scale = controller.drive(Tween(begin: 1.0, end: .96));
  void release() {
    if (!mounted || controller.value == 0 && !controller.isAnimating) return;
    if (controller.value < .85 && controller.isAnimating) {
      controller.forward().whenCompleteOrCancel(() {
        if (mounted && controller.isCompleted) bounce();
      });
    } else {
      bounce();
    }
  }

  void bounce() {
    controller.animateBack(
      0,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOutBack,
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sound = context
        .dependOnInheritedWidgetOfExactType<SoundScope>()
        ?.sound;
    final light =
        MediaQuery.disableAnimationsOf(context) ||
        sound?.settings.light == true;
    return Listener(
      onPointerDown: widget.enabled
          ? (_) {
              sound?.play('click');
              if (!light) controller.forward();
            }
          : null,
      onPointerUp: (_) => release(),
      onPointerCancel: (_) => release(),
      child: ScaleTransition(scale: scale, child: widget.child),
    );
  }
}

Widget label(String text, {TextStyle style = strong}) => FittedBox(
  fit: BoxFit.scaleDown,
  child: Text(text, style: style, maxLines: 1),
);

class GameButton extends StatelessWidget {
  const GameButton(
    this.text,
    this.onTap, {
    this.skin = 'tombol-utama',
    this.icon,
    super.key,
  });
  final String text, skin;
  final VoidCallback? onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => frame(
    onTap == null ? 'tombol-nonaktif' : skin,
    SizedBox(
      width: double.infinity,
      height: 52,
      child: Press(
        enabled: onTap != null,
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: cream,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            minimumSize: const Size(48, 48),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: cream, size: 21),
                  const SizedBox(width: 8),
                ],
                Text(text, style: strong.copyWith(fontSize: 17)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Widget toolButton(String hint, Widget icon, VoidCallback? action) => Press(
  enabled: action != null,
  child: IconButton(
    tooltip: hint,
    style: IconButton.styleFrom(
      minimumSize: const Size(48, 48),
      foregroundColor: cream,
      padding: const EdgeInsets.all(3),
    ),
    onPressed: action,
    icon: icon,
  ),
);

class Panel extends StatelessWidget {
  const Panel(this.heading, this.children, {this.close = true, super.key});
  final String heading;
  final List<Widget> children;
  final bool close;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: frame(
          'panel-kotak',
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 17, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (heading.isNotEmpty) ...[
                  Row(
                    children: [
                      if (close) const SizedBox(width: 38),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: label(heading, style: titleStyle),
                        ),
                      ),
                      if (close)
                        toolButton(
                          'Tutup',
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              art('popup/tombol-tutup', width: 36),
                              const Icon(Icons.close, size: 20),
                            ],
                          ),
                          () => Navigator.pop(context),
                        ),
                    ],
                  ),
                  art(
                    'popup/garis-pemisah',
                    height: 6,
                    width: double.infinity,
                    fit: BoxFit.fill,
                  ),
                  gap,
                ],
                ...children,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<T?> dialog<T>(BuildContext context, Widget body) => showDialog<T>(
  context: context,
  animationStyle: AnimationStyle.noAnimation,
  barrierColor: const Color(0xbc001f1d),
  builder: (_) => Material(
    type: MaterialType.transparency,
    child: SafeArea(child: body),
  ),
);

Future<bool> confirm(
  BuildContext context,
  String heading,
  String body,
  String action,
) async =>
    await dialog<bool>(
      context,
      Builder(
        builder: (ctx) => Panel(heading, [
          Text(body, textAlign: TextAlign.center),
          gap,
          GameButton(
            action,
            () => Navigator.pop(ctx, true),
            skin: 'tombol-peringatan',
          ),
          gap,
          GameButton(
            'Batal',
            () => Navigator.pop(ctx, false),
            skin: 'tombol-sekunder',
          ),
        ]),
      ),
    ) ??
    false;

Widget playerCount(int value, ValueChanged<int> change) => Column(
  children: [
    const Text('Jumlah pemain', style: strong),
    gap,
    Row(
      children: [
        for (final count in [2, 3, 4])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Semantics(
                selected: value == count,
                label: '$count pemain',
                child: GameButton(
                  '$count',
                  () => change(count),
                  skin: 'pilihan-${value == count ? 'terpilih' : 'biasa'}',
                  icon: value == count ? Icons.check : null,
                ),
              ),
            ),
          ),
      ],
    ),
  ],
);

void notice(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
    );
}
