import 'package:flutter/material.dart';
import '../../core/assets/art.dart';
import '../../services/storage/wallet.dart';
import '../../widgets/rimba.dart';
import 'rimba_art.dart';
import 'shop.dart';

const _groups = {
  'Dadu': ['d0', 'd1', 'd2', 'd3'],
  'Latar': ['b0', 'b1', 'b2', 'b3'],
  'Profil': ['f1', 'f2', 'c1', 'j1'],
  'Efek': ['t1', 'g1', 'v1', 'e1'],
};
const _notes = {
  'f1': 'Bingkai pirus di sekeliling avatar.',
  'f2': 'Hadiah juara turnamen.',
  't1': 'Kilau mengikuti langkah pion.',
  'g1': 'Cahaya keemasan saat dadu dilempar.',
  'v1': 'Bintang menghiasi layar kemenangan.',
  'e1': 'Cahaya di sekeliling emote.',
  'c1': 'Nama pemain berwarna pirus.',
  'j1': 'Gelar Penjaga Kuil di profil pemain.',
};

class Inventory extends StatefulWidget {
  const Inventory(this.w, {super.key});
  final Wallet w;
  @override
  State<Inventory> createState() => _InventoryState();
}

class _InventoryState extends State<Inventory> {
  Wallet get w => widget.w;
  String group = 'Dadu';
  late String selected = 'd${w.dice}';
  bool saving = false;
  String name(String id) => shopNames[id] ?? cosmetics[id]!.$1;
  int price(String id) => prices[id] ?? cosmetics[id]?.$3 ?? 0;
  bool active(String id) =>
      (id[0] == 'd' ? w.dice : w[id[0]]) == int.parse(id[1]);
  bool temporary(String id) => id == 'd2' && active(id) && !w.owns(id);
  String status(String id) {
    if (temporary(id)) return 'Sementara';
    if (active(id)) return 'Dipakai';
    if (w.owns(id)) return 'Dimiliki';
    return price(id) == 0 ? 'Terkunci' : '${price(id)} koin';
  }

  Future<void> apply() async {
    if (saving) return;
    final id = selected, cost = price(id), buy = !w.owns(id);
    final takeOff = active(id) && cosmetics.containsKey(id);
    final endsTrial = id.startsWith('d') && temporary('d2') && id != 'd2';
    if (buy && (cost == 0 || w.coins < cost)) return;
    try {
      if (buy || endsTrial) {
        final ok = await dialog<bool>(
          context,
          Builder(
            builder: (ctx) => Panel(buy ? 'Beli dan pakai?' : 'Ganti dadu?', [
              SizedBox.square(dimension: 84, child: icon(id, 84)),
              gap,
              label(name(id), style: numberStyle),
              if (buy) ...[
                gap,
                Text(
                  'Harga $cost koin • Sisa ${w.coins - cost} koin',
                  textAlign: TextAlign.center,
                ),
              ],
              if (endsTrial) ...[
                gap,
                const Text(
                  'Mengganti dadu akan mengakhiri masa pakai gratis Kraken.',
                  textAlign: TextAlign.center,
                ),
              ],
              gap,
              GameButton(
                buy ? 'Beli • $cost koin' : 'Pakai dadu',
                () => Navigator.pop(ctx, true),
              ),
              gap,
              GameButton(
                'Batal',
                () => Navigator.pop(ctx, false),
                skin: 'tombol-sekunder',
              ),
            ]),
          ),
        );
        if (!mounted || ok != true) return;
      }
      if (saving) return;
      setState(() => saving = true);
      final ok = await w.use(takeOff ? '${id[0]}0' : id);
      if (mounted && !ok) {
        notice(
          context,
          'Perubahan belum tersimpan. Periksa saldo dan coba lagi.',
        );
      }
    } finally {
      if (mounted && saving) setState(() => saving = false);
    }
  }

  Widget icon(String id, double size) {
    if (id[0] == 'b') {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.asset(
          imagePath(scenes[int.parse(id[1])]),
          cacheWidth: 156,
          alignment: Alignment.topCenter,
          fit: BoxFit.cover,
        ),
      );
    }
    if (id[0] == 'd' || id == 'g1') {
      final face = id == 'g1' ? 'd${w.dice}' : id;
      return Image.asset(
        imagePath(face == 'd0' ? 'dice/dadu-6' : 'store/$face-6'),
        cacheWidth: 156,
        fit: BoxFit.contain,
      );
    }
    if (id == 'v1') {
      return Image.asset(trophy, cacheHeight: 360, fit: BoxFit.contain);
    }
    if (id == 'e1') return art('emoji/emote-keren');
    if (id == 'j1') {
      return sprite('profil-peta', 226, 886, 179, 180, oval: true);
    }
    if (id == 'c1') {
      return Center(
        child: label(
          'Aa',
          style: titleStyle.copyWith(color: sea, fontSize: size * .72),
        ),
      );
    }
    final ring = id == 'f2' ? Colors.amber : sea;
    return Stack(
      alignment: Alignment.center,
      children: [
        if (id != 't1')
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ring, width: size * .05),
              boxShadow: [
                BoxShadow(color: ring.withValues(alpha: .3), blurRadius: 10),
              ],
            ),
          ),
        avatar(w['animal'], size * .81),
        if (id == 'f2')
          Align(
            alignment: Alignment.topCenter,
            child: Icon(Icons.diamond_rounded, color: gold, size: size * .3),
          ),
        if (id == 't1')
          Align(
            alignment: Alignment.bottomLeft,
            child: Icon(Icons.auto_awesome, color: gold, size: size * .48),
          ),
      ],
    );
  }

  Widget showcase() {
    final id = selected;
    final bg = id[0] == 'b', dice = id[0] == 'd';
    final scene = bg || dice ? int.parse(id[1]) : w['b'];
    final detail = temporary(id)
        ? 'Aktif sementara hingga kamu mengganti dadu atau waktunya habis.'
        : _notes[id] ?? 'Mengubah latar dan warna panel.';
    return trim(
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: Image.asset(
                imagePath(scenes[scene]),
                fit: BoxFit.cover,
                alignment: const Alignment(0, -.8),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xff031e22),
                      Color(0xd9042227),
                      Color(0x14031f26),
                    ],
                    stops: [0, .43, 1],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        label(
                          status(id).toUpperCase(),
                          style: strong.copyWith(
                            letterSpacing: 1.3,
                            color: gold,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          name(id),
                          style: titleStyle.copyWith(fontSize: 24),
                        ),
                        const SizedBox(height: 6),
                        if (dice && !temporary(id))
                          Row(
                            children: [
                              for (var i = 1; i <= 6; i++)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 3),
                                    child: Image.asset(
                                      imagePath(
                                        id == 'd0'
                                            ? 'dice/dadu-$i'
                                            : 'store/$id-$i',
                                      ),
                                      cacheWidth: 96,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                            ],
                          )
                        else
                          Text(
                            detail,
                            style: const TextStyle(
                              color: cream,
                              fontSize: 14,
                              height: 1.2,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: SizedBox(
                      height: 108,
                      child: bg
                          ? null
                          : Stack(
                              alignment: Alignment.center,
                              children: [
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      colors: [gold, Colors.transparent],
                                    ),
                                  ),
                                  child: SizedBox.expand(),
                                ),
                                FittedBox(
                                  child: SizedBox.square(
                                    dimension: 84,
                                    child: icon(id, 84),
                                  ),
                                ),
                                const Positioned(
                                  right: 0,
                                  top: 0,
                                  child: Icon(
                                    Icons.auto_awesome,
                                    size: 20,
                                    color: cream,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      radius: 18,
      outline: 1.6,
    );
  }

  Widget tile(String id) {
    final chosen = selected == id, equipped = active(id);
    return Expanded(
      child: Semantics(
        selected: chosen,
        child: Press(
          enabled: !saving,
          child: TextButton(
            key: ValueKey('collect-$id'),
            onPressed: saving ? null : () => setState(() => selected = id),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 88),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              side: BorderSide(
                width: chosen ? 2 : 1,
                color: chosen ? gold : const Color(0x596dc8b4),
              ),
              backgroundColor: chosen
                  ? const Color(0xff28584a)
                  : const Color(0x65021820),
              overlayColor: gold,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: id[0] == 'b' ? 76 : 44,
                        height: 44,
                        child: icon(id, 44),
                      ),
                      const SizedBox(height: 3),
                      SizedBox(
                        width: double.infinity,
                        height: 20,
                        child: label(
                          name(id),
                          style: strong.copyWith(fontSize: 15),
                        ),
                      ),
                      label(
                        status(id),
                        style: strong.copyWith(
                          fontSize: 13,
                          color: equipped ? sea : gold,
                        ),
                      ),
                    ],
                  ),
                  if (equipped)
                    const Positioned(
                      right: 3,
                      top: 2,
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: sea,
                        size: 17,
                      ),
                    ),
                  if (!equipped && !w.owns(id) && price(id) == 0)
                    const Positioned(
                      right: 2,
                      top: 2,
                      child: Icon(Icons.lock_rounded, color: gold, size: 17),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget action() {
    final id = selected, cost = price(id), on = active(id), owned = w.owns(id);
    final text = saving
        ? 'Menyimpan…'
        : on && cosmetics.containsKey(id)
        ? 'Lepas'
        : on
        ? 'Sedang dipakai'
        : owned
        ? 'Pakai'
        : cost == 0
        ? 'Hadiah turnamen • Menyusul'
        : w.coins < cost
        ? 'Kurang ${cost - w.coins} koin'
        : 'Beli dan pakai • $cost koin';
    final disabled =
        saving ||
        on && !cosmetics.containsKey(id) ||
        !owned && (cost == 0 || w.coins < cost);
    if (disabled) {
      return Semantics(
        liveRegion: true,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white24),
            borderRadius: BorderRadius.circular(16),
            color: Colors.black26,
          ),
          child: label(
            text,
            style: numberStyle.copyWith(fontSize: 18, color: on ? sea : cream),
          ),
        ),
      );
    }
    return Press(
      child: FilledButton.icon(
        onPressed: apply,
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(double.infinity, 52)),
          shadowColor: const WidgetStatePropertyAll(Color(0x66061912)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.pressed)
                ? const Color(0xffffa738)
                : s.contains(WidgetState.hovered) ||
                      s.contains(WidgetState.focused)
                ? const Color(0xffffec98)
                : const Color(0xffffce65),
          ),
          foregroundColor: const WidgetStatePropertyAll(Color(0xff40270c)),
          elevation: const WidgetStatePropertyAll(5),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        icon: Icon(
          on
              ? Icons.remove_circle_outline
              : owned
              ? Icons.check_circle_outline
              : Icons.shopping_bag_rounded,
        ),
        label: label(
          text,
          style: numberStyle.copyWith(
            fontSize: 19,
            color: const Color(0xff40270c),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: w,
    builder: (_, _) {
      final ids = _groups[group]!;
      return Panel('Koleksi', [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: label(
                  '${ids.where(w.owns).length} dari ${ids.length} dimiliki',
                ),
              ),
            ),
            const Icon(Icons.monetization_on_rounded, color: gold, size: 21),
            const SizedBox(width: 5),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: label(
                '${w.coins} koin',
                style: strong.copyWith(color: gold),
              ),
            ),
          ],
        ),
        gap,
        showcase(),
        gap,
        Row(
          children: [
            for (final tab in _groups.keys)
              Expanded(
                child: Semantics(
                  selected: group == tab,
                  child: Press(
                    enabled: !saving,
                    child: TextButton(
                      onPressed: saving
                          ? null
                          : () => setState(() {
                              group = tab;
                              final ids = _groups[group]!;
                              selected =
                                  ids.where(active).firstOrNull ?? ids.first;
                            }),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        backgroundColor: group == tab
                            ? const Color(0xfff6d080)
                            : null,
                      ),
                      child: label(
                        tab,
                        style: strong.copyWith(
                          fontSize: 16,
                          color: group == tab ? pine : cream,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        gap,
        for (var i = 0; i < ids.length; i += 2) ...[
          Row(
            children: [
              tile(ids[i]),
              const SizedBox(width: 10),
              tile(ids[i + 1]),
            ],
          ),
          gap,
        ],
        action(),
      ]);
    },
  );
}
