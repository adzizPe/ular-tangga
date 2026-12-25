import 'package:flutter/material.dart';
import '../../core/assets/art.dart';
import '../../widgets/rimba.dart';

class Victory extends StatelessWidget {
  const Victory(
    this.name,
    this.seat,
    this.light,
    this.again,
    this.menu, {
    this.guest = false,
    super.key,
  });
  final String name;
  final int seat;
  final bool light, guest;
  final VoidCallback? again, menu;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xcb001e21),
    child: Panel('', [
      SizedBox(
        height: 154,
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (!light)
              Positioned.fill(
                child: RepaintBoundary(
                  child: Image.asset(
                    confetti,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            Image.asset(trophy, height: 146, filterQuality: FilterQuality.high),
            Positioned(
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: pine,
                  border: Border.all(color: gold, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: avatar(seat, 40),
                ),
              ),
            ),
          ],
        ),
      ),
      gap,
      const Text(
        'JUARA ULAR TANGGA',
        style: TextStyle(
          color: gold,
          fontSize: 13,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.5,
        ),
      ),
      gap,
      Semantics(
        liveRegion: true,
        child: label('$name menang!', style: titleStyle),
      ),
      const Text('Sampai di petak 100!'),
      const SizedBox(height: 24),
      GameButton(
        guest ? 'Menunggu pembuat ruang' : 'Main Lagi',
        again,
        icon: Icons.refresh,
      ),
      gap,
      GameButton(
        'Menu Utama',
        menu,
        icon: Icons.home_outlined,
        skin: 'tombol-sekunder',
      ),
    ], close: false),
  );
}
