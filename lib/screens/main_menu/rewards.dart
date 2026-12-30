import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../ads/ads.dart';
import '../../core/assets/art.dart';
import '../../services/storage/wallet.dart';
import '../../widgets/rimba.dart';
import 'shop.dart';
import 'rimba_art.dart';

class DailySpin extends StatefulWidget {
  const DailySpin(this.ads, {super.key});
  final Ads ads;
  @override
  State<DailySpin> createState() => _SpinState();
}

class _SpinState extends State<DailySpin> with SingleTickerProviderStateMixin {
  Wallet get w => widget.ads.sound.settings.wallet;
  bool busy = false, showingPrize = false;
  String message = '';
  late final wheel = AnimationController.unbounded(vsync: this)
    ..addListener(_tick);
  int _sector = 0;
  bool _quiet = false;

  void _tick() {
    final sector = (wheel.value * 8).floor();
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
    final result = await w.spin(bonus: bonus);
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
    final target = wheel.value.ceil() + 5 - (result.slot + .5) / 8;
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
    widget.ads.sound.play('confetti-pop-sound');
    await dialog<void>(
      context,
      _SpinPrize(result.slot, result.label, _quiet, w['animal']),
    );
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
        aspectRatio: .82,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: 620,
                  height: 765,
                  child: sprite('harian', 3, 159, 620, 765, round: 40),
                ),
              ),
            ),
            Positioned.fill(
              child: Align(
                alignment: const Alignment(0, .744),
                child: FractionallySizedBox(
                  widthFactor: .82,
                  child: RotationTransition(
                    turns: wheel,
                    child: sprite('harian', 59, 380, 508, 508, oval: true),
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: Align(
                alignment: Alignment(0, -.5),
                child: Icon(
                  Icons.arrow_drop_down_rounded,
                  color: Color(0xffffd651),
                  size: 64,
                ),
              ),
            ),
          ],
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
      const Text(
        '1 putaran gratis setiap hari. Video bonus opsional memberi 1 putaran tambahan. Hadiah hanya berlaku di game.',
        textAlign: TextAlign.center,
      ),
    ], close: !busy),
  );
}

class _SpinPrize extends StatelessWidget {
  const _SpinPrize(this.slot, this.prize, this.light, this.animal);
  final int animal;
  final int slot;
  final String prize;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final coins = prize.endsWith(' koin');
    final duplicate = coins && slot != 6 && slot != 7;
    final image = coins
        ? sprite('harian', 166, 410, 146, 120, oval: true)
        : switch (slot) {
            0 || 4 => art('store/card', width: 90),
            1 => art('store/d2-6', width: 86),
            2 => DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: pine,
                border: Border.all(color: sea, width: 4),
                boxShadow: const [BoxShadow(color: sea, blurRadius: 15)],
              ),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: avatar(animal, 76),
              ),
            ),
            3 => art('emoji/emote-keren', width: 90),
            _ => art('store/d3-6', width: 86),
          };
    final detail = duplicate
        ? 'Kamu sudah memiliki ${slot == 1 ? "Dadu Kraken" : prizes[slot]}. Hadiah diganti dengan koin.'
        : coins || slot == 0 || slot == 4
        ? 'Hadiah sudah masuk ke saldo.'
        : slot == 1
        ? 'Masa aktif dadu Kraken bertambah 24 jam.'
        : slot == 5
        ? 'Dadu permanen ini tersimpan di Koleksi.'
        : 'Hadiah tersimpan di Koleksi.';
    return Panel('Selamat!', [
      SizedBox(
        height: 180,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Positioned.fill(child: CustomPaint(painter: _Sunburst())),
            if (!light)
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
            if (!light) const Glints(),
            const Align(
              alignment: Alignment(0, -.95),
              child: Icon(Icons.star_rounded, size: 40, color: gold),
            ),
          ],
        ),
      ),
      Semantics(
        liveRegion: true,
        child: label(
          prize,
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
