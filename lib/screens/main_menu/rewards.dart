import 'package:flutter/material.dart';
import '../../ads/ads.dart';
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

class _SpinState extends State<DailySpin> {
  Wallet get w => widget.ads.sound.settings.wallet;
  bool busy = false;
  double turns = 0;
  String message = '', pending = '';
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
    pending = result.label;
    setState(() => turns = turns.ceil() + 5 - (result.slot + .5) / 8);
  }

  @override
  Widget build(BuildContext context) => Panel('Spin Harian', [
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
                child: AnimatedRotation(
                  turns: turns,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? const Duration(milliseconds: 80)
                      : const Duration(milliseconds: 2400),
                  curve: Curves.easeOutQuart,
                  onEnd: () {
                    if (mounted) {
                      setState(() {
                        busy = false;
                        message = 'Kamu mendapat $pending!';
                      });
                    }
                  },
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
      busy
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
    ExpansionTile(
      title: const Text('Peluang hadiah'),
      children: const [
        Text(
          '5–25 koin 40% • 100 koin 5% • Room Card 20% • Kraken 24 jam 15% • Bingkai Aurora 5% • Emote 10% • Phoenix 5%. Barang yang sudah dimiliki diganti 25 koin.',
        ),
      ],
    ),
  ]);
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
          '${w.completed} / ${missions.length} misi • Koin masuk otomatis',
          style: strong,
        ),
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
        GameButton(
          w['chest'] >= w.today
              ? 'Peti sudah dibuka'
              : 'Buka peti • 1 Room Card',
          w.completed == 5 && w['chest'] < w.today
              ? () async {
                  final ok = await w.chest();
                  if (context.mounted && ok) {
                    notice(context, '1 Room Card masuk ke saldo.');
                  }
                }
              : null,
          icon: Icons.card_giftcard,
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
