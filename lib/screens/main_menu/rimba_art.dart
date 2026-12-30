import 'package:flutter/material.dart';
import '../../core/assets/art.dart';
import '../../services/storage/wallet.dart';
import '../../widgets/rimba.dart';

/// Jendela atlas pada ilustrasi. Nilai saldo dan status selalu berasal dari pemain.
Widget sprite(
  String atlas,
  double x,
  double y,
  double w,
  double h, {
  bool oval = false,
  double round = 0,
}) {
  final menu = atlas == 'menu';
  final child = AspectRatio(
    aspectRatio: w / h,
    child: ClipRect(
      child: FittedBox(
        fit: BoxFit.fill,
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -x,
                top: -y,
                width: menu ? 852 : 1254,
                height: menu ? 1846 : 1254,
                child: Image.asset(
                  'assets/images/rimba/$atlas.png',
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return oval
      ? ClipOval(child: child)
      : ClipRRect(borderRadius: BorderRadius.circular(round), child: child);
}

const sea = Color(0xff30f7d9);
Widget gauge(double progress, {double height = 10}) => Container(
  width: double.infinity,
  height: height,
  padding: const EdgeInsets.all(1.5),
  decoration: BoxDecoration(
    color: const Color(0xff042720),
    border: Border.all(color: gold),
    borderRadius: BorderRadius.circular(24),
  ),
  child: FractionallySizedBox(
    alignment: Alignment.centerLeft,
    widthFactor: progress.clamp(0, 1),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffb6ffef), sea, Color(0xff029ba9)],
        ),
      ),
    ),
  ),
);

Widget trim(
  Widget child, {
  Color tint = const Color(0xff074634),
  double radius = 24,
  double outline = 2,
}) => Container(
  padding: EdgeInsets.all(outline),
  decoration: BoxDecoration(
    gradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xfffff5af),
        Color(0xffd37b14),
        Color(0xffffd75e),
        Color(0xff945309),
      ],
    ),
    borderRadius: BorderRadius.circular(radius),
    boxShadow: const [
      BoxShadow(color: Color(0x99000906), offset: Offset(0, 3), blurRadius: 4),
    ],
  ),
  child: Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(tint, Colors.white, .13)!,
          tint,
          Color.lerp(tint, Colors.black, .48)!,
        ],
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: const Color(0xff3c2904), width: 1.4),
    ),
    child: child,
  ),
);

Widget portrait(Wallet wallet, double size) => SizedBox.square(
  dimension: size,
  child: Stack(
    alignment: Alignment.center,
    children: [
      Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: pine,
          border: Border.all(
            color: switch (wallet['f']) {
              1 => sea,
              2 => Colors.orange,
              _ => gold,
            },
            width: size * .055,
          ),
          boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 5)],
        ),
      ),
      avatar(wallet['animal'], size * .84),
      if (wallet['f'] == 2)
        Align(
          alignment: Alignment.topCenter,
          child: Icon(Icons.diamond, color: gold, size: size * .32),
        ),
    ],
  ),
);

Widget upcoming(String title, {Widget? medal}) => Semantics(
  label: '$title, Menyusul',
  enabled: false,
  button: true,
  excludeSemantics: true,
  child: LayoutBuilder(
    builder: (_, bounds) {
      final compact = bounds.maxHeight < 50 || bounds.maxWidth > 230;
      final badge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: const Color(0xffffd680),
          border: Border.all(color: const Color(0xff65380a)),
        ),
        child: Text(
          'Menyusul',
          style: titleStyle.copyWith(
            fontSize: 12,
            color: const Color(0xff442a15),
          ),
        ),
      );
      if (medal != null) {
        return Stack(
          fit: StackFit.expand,
          children: [
            Opacity(opacity: .54, child: IgnorePointer(child: medal)),
            Align(
              alignment: const Alignment(0, -.14),
              child: FractionallySizedBox(
                heightFactor: .34,
                child: FittedBox(fit: BoxFit.scaleDown, child: badge),
              ),
            ),
          ],
        );
      }
      final heading = Opacity(
        opacity: .63,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events, color: gold, size: 22),
            const SizedBox(width: 5),
            Text(title, style: numberStyle),
          ],
        ),
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: .58,
            child: trim(
              const SizedBox.expand(),
              radius: 38,
              tint: const Color(0xff671c69),
              outline: 3,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 9),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: compact
                  ? Row(children: [heading, const SizedBox(width: 8), badge])
                  : Column(
                      children: [heading, const SizedBox(height: 2), badge],
                    ),
            ),
          ),
        ],
      );
    },
  ),
);

Widget touch(String title, VoidCallback? action, Widget child) => action == null
    ? child
    : Semantics(
        button: true,
        label: title,
        excludeSemantics: true,
        onTap: action,
        child: Press(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: action,
            child: child,
          ),
        ),
      );

Widget jewel(
  String title,
  IconData icon,
  VoidCallback action, {
  Color color = const Color(0xff095749),
  Widget? badge,
  double font = 21,
}) => touch(
  title,
  action,
  trim(
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: gold, size: 24),
          const SizedBox(width: 6),
          Flexible(
            child: label(
              title,
              style: titleStyle.copyWith(
                fontSize: font,
                shadows: const [
                  Shadow(color: Colors.black, offset: Offset(0, 2)),
                ],
              ),
            ),
          ),
          if (badge != null) ...[const SizedBox(width: 7), badge],
        ],
      ),
    ),
    radius: 38,
    tint: color,
    outline: 3,
  ),
);

Widget medallion(
  String title,
  int x,
  int y,
  VoidCallback? onTap, {
  bool ping = false,
}) => touch(
  title,
  onTap,
  LayoutBuilder(
    builder: (_, c) {
      final d = (c.maxHeight * .80).clamp(1.0, c.maxWidth);
      final top = (c.maxHeight - d * 1.16) / 2;
      return Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: top,
            child: SizedBox.square(
              dimension: d,
              child: sprite(
                'menu',
                x.toDouble(),
                y.toDouble(),
                135,
                135,
                oval: true,
              ),
            ),
          ),
          if (ping)
            Positioned(
              top: top,
              right: (c.maxWidth - d) / 2,
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                  border: Border.all(color: gold, width: 1.5),
                ),
              ),
            ),
          Positioned(
            top: top + d * .81,
            child: SizedBox(
              height: d * .36,
              width: c.maxWidth,
              child: trim(
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: label(
                      title,
                      style: titleStyle.copyWith(fontSize: 16),
                    ),
                  ),
                ),
                outline: 1.5,
              ),
            ),
          ),
        ],
      );
    },
  ),
);

class Glints extends StatefulWidget {
  const Glints({super.key});
  @override
  State<Glints> createState() => _GlintsState();
}

class _GlintsState extends State<Glints> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat(reverse: true, count: 2);
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: FadeTransition(
      opacity: controller,
      child: const Stack(
        children: [
          Align(
            alignment: Alignment(-.78, .34),
            child: Icon(Icons.auto_awesome, color: gold, size: 23),
          ),
          Align(
            alignment: Alignment(.8, -.56),
            child: Icon(Icons.auto_awesome, color: cream, size: 18),
          ),
        ],
      ),
    ),
  );
}
