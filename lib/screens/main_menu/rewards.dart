import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../ads/ads.dart';
import '../../core/assets/art.dart';
import '../../services/storage/wallet.dart';
import '../../widgets/rimba.dart';
import 'shop.dart';
import 'rimba_art.dart';

class DailySpin extends StatefulWidget {
  const DailySpin(this.ads, {super.key, this.random});
  final math.Random? random;
  final Ads ads;
  @override
  State<DailySpin> createState() => _SpinState();
}

class _SpinState extends State<DailySpin> with SingleTickerProviderStateMixin {
  Wallet get w => widget.ads.sound.settings.wallet;
  bool busy = false, showingPrize = false;
  String message = '';
  late final wheel = AnimationController.unbounded(
    vsync: this,
    value: .5 / spinSlots.length,
  )..addListener(_tick);
  int _sector = 0;
  bool _quiet = false;

  void _tick() {
    final sector = (wheel.value * spinSlots.length).floor();
    if (_sector == sector) return;
    // Jangan membunyikan ulang sektor yang terlewat saat satu frame terlambat.
    _sector = sector;
    if (!_quiet) widget.ads.sound.play('spin-tick');
  }

  @override
  void dispose() {
    wheel.dispose();
    super.dispose();
  }

  Future<void> spin() async {
    if (busy) return;
    final bonus = !w.freeSpin;
    setState(() {
      busy = true;
      message = '';
    });
    if (bonus) {
      final earned = await widget.ads.reward(
        () => mounted && ModalRoute.of(context)?.isCurrent == true,
      );
      if (!earned) {
        if (mounted) {
          setState(() {
            busy = false;
            message = 'Video belum selesai atau belum tersedia.';
          });
        }
        return;
      }
    }
    final result = await w.spin(bonus: bonus, random: widget.random);
    if (!mounted) return;
    if (result == null) {
      setState(() {
        busy = false;
        message = 'Putaran ini tidak tersedia.';
      });
      return;
    }
    _quiet =
        MediaQuery.disableAnimationsOf(context) ||
        widget.ads.sound.settings.light;
    final remaining = (-spinCenter(result.slot) - wheel.value) % 1;
    final target = wheel.value + 4 + remaining;
    try {
      await wheel
          .animateTo(
            target,
            curve: const Cubic(.18, .45, .38, 1),
            duration: Duration(milliseconds: _quiet ? 80 : 3100),
          )
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    setState(() => showingPrize = true);
    if (!_quiet) await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    if (result.reward != SpinReward.zonk) {
      widget.ads.sound.play('confetti-pop-sound');
    }
    await dialog<void>(context, _SpinPrize(result.reward, _quiet));
    if (mounted) {
      setState(() {
        busy = false;
        showingPrize = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Panel('Spin Harian', [
      balance(w),
      AspectRatio(
        aspectRatio: 620 / 765,
        child: FittedBox(
          child: SizedBox(
            width: 620,
            height: 765,
            child: Stack(
              children: [
                Positioned.fill(
                  child: sprite('harian', 3, 159, 620, 765, round: 40),
                ),
                Positioned(
                  left: 56,
                  top: 221,
                  width: 508,
                  height: 508,
                  child: RotationTransition(
                    turns: wheel,
                    child: RepaintBoundary(child: _PrizeWheel(wheel)),
                  ),
                ),
                Positioned(
                  left: 253,
                  top: 418,
                  width: 114,
                  height: 114,
                  child: sprite('harian', 256, 577, 114, 114, oval: true),
                ),
                // Penunjuk merah dari ilustrasi asli tetap diam saat roda berputar.
                Positioned(
                  left: 276,
                  top: 151,
                  child: _AtlasIcon.pointer.image,
                ),
              ],
            ),
          ),
        ),
      ),
      if (message.isNotEmpty)
        Text(message, style: strong, textAlign: TextAlign.center),
      gap,
      GameButton(
        busy && !showingPrize
            ? 'Memutar…'
            : w.freeSpin
            ? 'Putar Gratis'
            : w.bonusSpin
            ? 'Tonton video • Putar lagi'
            : 'Kembali besok',
        busy || (!w.freeSpin && !w.bonusSpin) ? null : spin,
        icon: w.freeSpin ? Icons.rotate_right : Icons.ondemand_video,
      ),
      gap,
      Text(
        w.freeSpin
            ? 'Gratis sekali sehari. Peluang tiap petak berbeda, termasuk zonk.'
            : w.bonusSpin
            ? 'Tonton satu video sampai selesai untuk 1 putaran tambahan. Hasil acak dan bisa zonk.'
            : 'Semua putaran hari ini sudah digunakan.',
        textAlign: TextAlign.center,
      ),
    ], close: !busy),
  );
}

// Nol berada tepat di atas. Sektor dan animasi memakai sudut pusat yang sama.
double spinCenter(int slot) => (slot + .5) / spinSlots.length;

class _PrizeWheel extends StatelessWidget {
  const _PrizeWheel(this.wheel);
  final Animation<double> wheel;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _Sectors(),
    child: Stack(
      fit: StackFit.expand,
      children: [
        for (final (i, slot) in spinSlots.indexed)
          Transform.rotate(
            angle: 2 * math.pi * spinCenter(i),
            child: Align(
              alignment: const Alignment(0, -.83),
              child: FractionallySizedBox(
                widthFactor: .17,
                heightFactor: .185,
                child: AnimatedBuilder(
                  animation: wheel,
                  builder: (_, child) => Transform.rotate(
                    angle: -2 * math.pi * (wheel.value + spinCenter(i)),
                    child: child,
                  ),
                  child: RepaintBoundary(
                    child: _PrizeIcon(slot.reward, key: ValueKey('sector-$i')),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Sectors extends CustomPainter {
  const _Sectors();
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const colors = [
      Color(0xff008e70),
      Color(0xffda1f4f),
      Color(0xff008366),
      Color(0xff9635b0),
    ];
    final step = 2 * math.pi / spinSlots.length;
    for (int i = 0; i < spinSlots.length; i++) {
      final color = colors[i % colors.length];
      final fill = Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(color, Colors.black, .50)!,
            color,
            Color.lerp(color, Colors.black, .48)!,
          ],
          stops: const [0, .65, 1],
        ).createShader(rect);
      final start = i * step - math.pi / 2;
      canvas.drawArc(rect, start, step, true, fill);
    }
    for (final (color, width) in const [
      (Color(0x990f0400), 10.0),
      (Color(0xffc87a12), 6.0),
      (Color(0xffffdf89), 3.0),
    ]) {
      final stroke = Paint()
        ..color = color
        ..strokeWidth = width
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < spinSlots.length; i++) {
        canvas.drawLine(
          center,
          center + Offset.fromDirection(i * step - math.pi / 2, radius),
          stroke,
        );
      }
      canvas.drawCircle(center, radius - 1, stroke);
    }
  }

  @override
  bool shouldRepaint(_Sectors oldDelegate) => false;
}

// Siluet dalam koordinat asli harian.png. Gunakan gambar yang sama pada
// roda dan hasil tanpa membawa warna petak atau hadiah di sebelahnya.
enum _AtlasIcon {
  pointer,
  card,
  coins,
  chest,
  wolf;

  Path get outline => switch (this) {
    pointer =>
      Path()
        ..moveTo(279, 310)
        ..lineTo(345, 310)
        ..lineTo(345, 347)
        ..lineTo(315, 404)
        ..lineTo(310, 404)
        ..lineTo(279, 345)
        ..close(),
    card =>
      Path()
        ..moveTo(339, 444)
        ..lineTo(422, 411)
        ..lineTo(438, 422)
        ..lineTo(453, 458)
        ..lineTo(447, 477)
        ..lineTo(365, 509)
        ..lineTo(347, 498)
        ..lineTo(332, 462)
        ..close(),
    coins =>
      Path()
        ..moveTo(181, 457)
        ..quadraticBezierTo(184, 444, 210, 442)
        ..lineTo(211, 428)
        ..cubicTo(215, 410, 268, 409, 270, 429)
        ..lineTo(271, 443)
        ..cubicTo(313, 454, 297, 519, 248, 500)
        ..lineTo(237, 492)
        ..quadraticBezierTo(187, 503, 181, 480)
        ..close(),
    chest =>
      Path()
        ..moveTo(86, 560)
        ..quadraticBezierTo(85, 520, 111, 519)
        ..lineTo(176, 512)
        ..quadraticBezierTo(202, 512, 203, 559)
        ..lineTo(198, 562)
        ..lineTo(198, 602)
        ..lineTo(128, 617)
        ..lineTo(91, 602)
        ..lineTo(91, 562)
        ..close(),
    wolf =>
      Path()
        ..moveTo(345, 745)
        ..lineTo(368, 758)
        ..lineTo(387, 758)
        ..lineTo(406, 745)
        ..lineTo(419, 783)
        ..lineTo(431, 811)
        ..lineTo(418, 830)
        ..quadraticBezierTo(386, 893, 337, 844)
        ..lineTo(322, 813)
        ..lineTo(335, 785)
        ..close(),
  };

  Widget get image {
    final path = outline;
    final box = path.getBounds();
    return SizedBox.fromSize(
      size: box.size,
      child: ClipPath(
        clipper: _AtlasClip(this),
        child: sprite('harian', box.left, box.top, box.width, box.height),
      ),
    );
  }
}

class _AtlasClip extends CustomClipper<Path> {
  const _AtlasClip(this.icon);
  final _AtlasIcon icon;
  @override
  Path getClip(Size size) {
    final path = icon.outline;
    return path.shift(-path.getBounds().topLeft);
  }

  @override
  bool shouldReclip(_AtlasClip oldClipper) => icon != oldClipper.icon;
}

class _PrizeIcon extends StatelessWidget {
  const _PrizeIcon(this.reward, {super.key, this.onWheel = true});
  final SpinReward reward;
  final bool onWheel;
  @override
  Widget build(BuildContext context) {
    final image = switch (reward) {
      SpinReward.zonk => art('emoji/emote-sedih', width: 108),
      SpinReward.card => _AtlasIcon.card.image,
      SpinReward.experience => _AtlasIcon.wolf.image,
      SpinReward.fiveCoins || SpinReward.tenCoins => _AtlasIcon.chest.image,
      _ => _AtlasIcon.coins.image,
    };
    final picture = FittedBox(child: image);
    if (!onWheel) return picture;
    return Semantics(
      label: reward.label,
      excludeSemantics: true,
      child: Column(
        children: [
          Expanded(child: picture),
          SizedBox(
            height: 27,
            child: label(
              reward == SpinReward.card ? 'Room Card' : reward.label,
              style: titleStyle.copyWith(
                fontSize: 29,
                shadows: const [
                  Shadow(
                    color: Colors.black,
                    offset: Offset(1, 2),
                    blurRadius: 3,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpinPrize extends StatelessWidget {
  const _SpinPrize(this.reward, this.light);
  final SpinReward reward;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final won = reward != SpinReward.zonk;
    final image = _PrizeIcon(
      reward,
      onWheel: false,
      key: const ValueKey('prize-icon'),
    );
    final detail = switch (reward) {
      SpinReward.zonk => 'Kali ini kamu belum mendapat hadiah.',
      SpinReward.card => 'Room Card sudah ditambahkan ke saldo.',
      SpinReward.experience => 'EXP sudah ditambahkan ke profilmu.',
      _ => 'Koin sudah masuk ke saldo.',
    };
    return Panel(won ? 'Selamat!' : 'Belum beruntung', [
      SizedBox(
        height: 180,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (won)
              const Positioned.fill(child: CustomPaint(painter: _Sunburst())),
            if (won && !light)
              Positioned.fill(
                child: RepaintBoundary(
                  child: Image.asset(confetti, fit: BoxFit.cover),
                ),
              ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: light ? 1 : .65, end: 1),
              duration: Duration(milliseconds: light ? 0 : 340),
              curve: Curves.easeOutBack,
              child: Container(
                padding: const EdgeInsets.all(16),
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    colors: [Color(0xff407868), Color(0xff042f30)],
                  ),
                  border: Border.all(color: gold, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Color(0x77ffbe31), blurRadius: 24),
                  ],
                ),
                child: Center(child: image),
              ),
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
            ),
            if (won && !light) const Glints(),
            if (won)
              const Align(
                alignment: Alignment(0, -.95),
                child: Icon(Icons.star_rounded, size: 40, color: gold),
              ),
          ],
        ),
      ),
      Semantics(
        key: const ValueKey('prize-label'),
        liveRegion: true,
        child: label(
          reward.label,
          style: titleStyle.copyWith(color: gold, fontSize: 26),
        ),
      ),
      gap,
      Text(detail, textAlign: TextAlign.center),
      const SizedBox(height: 20),
      GameButton('Lanjutkan', () => Navigator.pop(context)),
    ], close: false);
  }
}

class _Sunburst extends CustomPainter {
  const _Sunburst();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width / 2, size.height * .8);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(center.dx, center.dy);
    canvas.scale(1, size.height / (2 * radius));
    final area = Rect.fromCircle(center: Offset.zero, radius: radius);
    final glow = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xe6fff1ae), Color(0x88ffbd4b), Color(0x00ffb829)],
        stops: [0, .48, 1],
      ).createShader(area);
    for (var i = 0; i < 24; i++) {
      canvas.drawArc(area, 2 * math.pi * i / 24, math.pi / 24, true, glow);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Sunburst oldDelegate) => false;
}

class DailyTasks extends StatelessWidget {
  const DailyTasks(this.ads, {super.key});
  final Ads ads;
  @override
  Widget build(BuildContext context) {
    final w = ads.sound.settings.wallet;
    return ListenableBuilder(
      listenable: w,
      builder: (_, child) => Panel('Misi Harian', [
        SizedBox(
          height: 132,
          child: sprite('harian', 676, 151, 530, 273, round: 35),
        ),
        gap,
        gauge(w.completed / missions.length, height: 15),
        gap,
        Text(
          '${w.completed} / ${missions.length} misi • Hadiah otomatis',
          style: strong,
        ),
        if (w.newBonusCoins > 0) ...[
          gap,
          Text(
            'Bonus misi berulang +${w.newBonusCoins} koin',
            style: strong.copyWith(color: gold),
            textAlign: TextAlign.center,
          ),
        ],
        gap,
        for (final (i, m) in missions.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: trim(
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                child: Row(
                  children: [
                    if (i < 4)
                      SizedBox(
                        width: 35,
                        child: sprite(
                          'harian',
                          659,
                          [515, 630, 752, 873][i].toDouble(),
                          104,
                          93,
                          oval: true,
                        ),
                      )
                    else
                      const Icon(Icons.groups, color: gold, size: 35),
                    const SizedBox(width: 7),
                    Expanded(child: Text(m.$1, style: strong)),
                    const Icon(Icons.monetization_on, color: gold, size: 19),
                    Text(' ${m.$3}  '),
                    if (w.progress(i) >= m.$2)
                      const Icon(
                        Icons.check_circle,
                        color: Colors.lightGreenAccent,
                      )
                    else
                      Text('${w.progress(i)}/${m.$2}'),
                  ],
                ),
              ),
              radius: 18,
            ),
          ),
        gap,
        GameButton(
          'Misi video dan bonus',
          () => dialog(context, Shop(ads, true)),
          skin: 'tombol-sekunder',
        ),
      ]),
    );
  }
}
