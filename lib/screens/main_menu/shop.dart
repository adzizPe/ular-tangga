import '../../services/billing.dart';
import 'package:flutter/material.dart';
import '../../ads/ads.dart';
import '../../core/assets/art.dart';
import '../../services/storage/wallet.dart';
import '../../widgets/rimba.dart';

class ShopLinks extends StatelessWidget {
  const ShopLinks(this.ads, {this.open, super.key});
  final Ads ads;
  final Future<void> Function(Future<void> Function())? open;
  @override
  Widget build(BuildContext context) {
    void show(bool missions) {
      Future<void> visit() => dialog(context, Shop(ads, missions));
      if (open == null) {
        visit();
      } else {
        open!(visit);
      }
    }

    return Row(
      children: [
        Expanded(
          child: GameButton(
            'Toko',
            () => show(false),
            icon: Icons.storefront_rounded,
            skin: 'tombol-sekunder',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: GameButton(
            'Misi',
            () => show(true),
            icon: Icons.emoji_events_rounded,
          ),
        ),
      ],
    );
  }
}

Widget balance(Wallet w) => Row(
  mainAxisAlignment: MainAxisAlignment.center,
  children: [
    const Icon(Icons.monetization_on_rounded, color: gold),
    const SizedBox(width: 5),
    Flexible(child: label('${w.coins} koin')),
    const SizedBox(width: 22),
    ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: art('store/card', width: 26),
    ),
    const SizedBox(width: 5),
    Flexible(child: label('${w.cards} kartu')),
  ],
);

const shopNames = {
  'card': 'Kartu Room',
  'b0': 'Rimba',
  'b1': 'Festival Lampion',
  'b2': 'Istana Aurora',
  'b3': 'Menara Gerhana',
  'd0': 'Klasik',
  'd1': 'Kitsune',
  'd2': 'Kraken',
  'd3': 'Phoenix Gerhana',
};

class Shop extends StatefulWidget {
  const Shop(this.ads, this.missions, {super.key});
  final Ads ads;
  final bool missions;
  @override
  State<Shop> createState() => _ShopState();
}

class _ShopState extends State<Shop> {
  Wallet get w => widget.ads.sound.settings.wallet;
  bool busy = false;
  String message = '';
  int page = 0;
  Future<void> use(String id) async {
    if (busy) return;
    final cost = prices[id] ?? 0;
    if (!w.owns(id)) {
      if (w.coins < cost) {
        setState(
          () => message =
              'Koin belum cukup. Selesaikan misi untuk mendapat koin.',
        );
        return;
      }
      if (!await confirm(
            context,
            'Beli ${shopNames[id]}?',
            'Gunakan $cost koin dari saldo ${w.coins} koin?',
            'Beli',
          ) ||
          !mounted) {
        return;
      }
    }
    setState(() => busy = true);
    final ok = await w.use(id);
    if (mounted) {
      setState(() {
        busy = false;
        message = ok
            ? (id == 'card'
                  ? '1 Kartu Room ditambahkan.'
                  : '${shopNames[id]} diterapkan.')
            : 'Perubahan gagal disimpan.';
      });
    }
  }

  Future<void> watch() async {
    if (busy) return;
    final count = w['ads'];
    setState(() {
      busy = true;
      message = 'Menyiapkan iklan…';
    });
    final earned = await widget.ads.reward(
      () => mounted && ModalRoute.of(context)?.isCurrent == true,
    );
    final ok = earned && await w.watch(count);
    if (mounted) {
      setState(() {
        busy = false;
        message = ok
            ? 'Hadiah masuk ke saldo.'
            : earned
            ? 'Hadiah gagal disimpan.'
            : 'Iklan belum tersedia atau belum selesai. Coba lagi nanti.';
      });
    }
  }

  Widget item(String id) {
    final card = id == 'card', bg = id.startsWith('b');
    final active = !card && w[id[0]].toString() == id[1];
    final owned = w.owns(id);
    final name = shopNames[id]!;
    final path = card
        ? 'store/card'
        : bg
        ? scenes[int.parse(id[1])]
        : id == 'd0'
        ? 'dice/dadu-6'
        : 'store/$id-6';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: frame(
        'kartu-status',
        Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Image.asset(
                  imagePath(path),
                  cacheWidth: 156,
                  width: 48,
                  height: 58,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(child: Text(name, style: strong)),
              const SizedBox(width: 5),
              SizedBox(
                width: 88,
                child: GameButton(
                  active
                      ? 'Aktif'
                      : owned
                      ? 'Pakai'
                      : '${prices[id]} koin',
                  active || busy ? null : () => use(id),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget progress(String title, int n, int goal, int prize) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: Text('$title  $n/$goal', style: strong)),
            Text('+$prize koin', style: strong.copyWith(color: gold)),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: n / goal,
          color: gold,
          backgroundColor: Colors.black26,
          minHeight: 7,
          borderRadius: BorderRadius.circular(6),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: w,
    builder: (_, child) => Panel(widget.missions ? 'Misi' : 'Toko', [
      balance(w),
      gap,
      if (message.isNotEmpty) ...[
        Semantics(
          liveRegion: true,
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: gold),
          ),
        ),
        gap,
      ],
      if (widget.missions) ...[
        progress('Menang vs Komputer', w['wins'], 5, 5),
        progress('Selesaikan Satu HP', w['local'], 2, 3),
        const Text(
          'Hadiah otomatis masuk setiap target tercapai. Misi dapat diulang.',
          textAlign: TextAlign.center,
        ),
        gap,
        frame(
          'kartu-status',
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                label(
                  'Tonton iklan pilihan',
                  style: titleStyle.copyWith(fontSize: 22),
                ),
                gap,
                for (var i = 0; i < 5; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(
                          i < w.step
                              ? Icons.check_circle
                              : i == w.step
                              ? Icons.play_circle_fill
                              : Icons.lock_outline,
                          color: i <= w.step ? gold : Colors.white54,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text('Iklan ke-${i + 1}')),
                        Text(
                          i == 4 ? '1 Kartu Room' : '+${rewards[i]} koin',
                          style: strong.copyWith(
                            color: i == w.step ? gold : cream,
                          ),
                        ),
                      ],
                    ),
                  ),
                gap,
                GameButton(
                  'Tonton • ${w.step == 4 ? '1 Kartu Room' : '+${rewards[w.step]} koin'}',
                  busy ? null : watch,
                  icon: Icons.ondemand_video,
                ),
              ],
            ),
          ),
        ),
      ] else ...[
        Row(
          children: [
            for (int i = 0; i < 3; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: GameButton(
                    ['Kartu', 'Latar', 'Dadu'][i],
                    () => setState(() {
                      page = i;
                      message = '';
                    }),
                    skin: page == i ? 'tombol-utama' : 'tombol-sekunder',
                  ),
                ),
              ),
          ],
        ),
        gap,
        if (page == 0) ...[
          item('card'),
          const Text(
            'Buat atau gabung room memakai satu kartu. Kartu juga bisa didapat dari misi iklan.',
            textAlign: TextAlign.center,
          ),
          if (widget.ads.config.origin.isEmpty)
            const Text(
              'Server room belum tersedia.',
              textAlign: TextAlign.center,
              style: TextStyle(color: gold),
            ),
        ] else
          for (int i = 0; i < 4; i++) item('${page == 1 ? 'b' : 'd'}$i'),
        gap,
        GameButton(
          'Beli koin',
          () => dialog(
            context,
            Builder(
              builder: (ctx) {
                final billing = BillingScope.of(ctx);
                if (billing == null || !billing.enabled) {
                  return const Panel('Beli koin', [
                    Text(
                      'Pembelian melalui Google Play belum tersedia. Koin bisa diperoleh dari Misi.',
                    ),
                  ]);
                }
                return Panel('Beli koin', [
                  const Text(
                    'Pembelian memakai uang asli melalui Google Play. Anak-anak perlu pendampingan orang tua. Saldo tersimpan di perangkat ini.',
                    textAlign: TextAlign.center,
                  ),
                  gap,
                  for (final p in billing.products) ...[
                    GameButton(
                      '${packs[p.id]} koin • ${p.price}',
                      billing.waiting
                          ? null
                          : () async {
                              if (await confirm(
                                    ctx,
                                    'Beli koin?',
                                    'Bayar ${p.price} untuk ${packs[p.id]} koin lewat Google Play?',
                                    'Lanjutkan',
                                  ) &&
                                  ctx.mounted) {
                                await billing.buy(p);
                              }
                            },
                    ),
                    gap,
                  ],
                  Text(billing.status),
                  gap,
                  GameButton(
                    'Periksa pembelian',
                    billing.waiting ? null : billing.start,
                    skin: 'tombol-sekunder',
                  ),
                ]);
              },
            ),
          ),
          icon: Icons.monetization_on_rounded,
          skin: 'tombol-sekunder',
        ),
      ],
    ]),
  );
}
