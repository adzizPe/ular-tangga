import 'package:flutter/material.dart';
import '../../game/models/match_state.dart';
import '../../core/assets/art.dart';
import '../../services/storage/wallet.dart';
import '../../multiplayer/arena.dart';
import '../../widgets/rimba.dart';
import 'shop.dart';
import 'rimba_art.dart';

class ProfilePanel extends StatelessWidget {
  const ProfilePanel(this.w, {super.key});
  final Wallet w;
  Future<void> edit(BuildContext context) async {
    var name = w.nickname, animal = w['animal'];
    await dialog(
      context,
      StatefulBuilder(
        builder: (ctx, refresh) => Panel('Ubah Profil', [
          TextFormField(
            initialValue: name,
            maxLength: 18,
            decoration: const InputDecoration(labelText: 'Nama samaran'),
            onChanged: (v) => name = v,
          ),
          const Text(
            'Gunakan huruf, angka, spasi, titik, - atau _. Hindari nama asli.',
          ),
          gap,
          Row(
            children: [
              for (int i = 0; i < 4; i++)
                Expanded(
                  child: touch(
                    animals[i],
                    () => refresh(() => animal = i),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i == animal ? gold : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: FittedBox(child: avatar(i, 58)),
                    ),
                  ),
                ),
            ],
          ),
          gap,
          GameButton('Simpan', () async {
            final ok = await w.rename(name, animal);
            if (!ctx.mounted) return;
            if (ok) {
              Navigator.pop(ctx);
            } else {
              notice(ctx, 'Periksa nama samaran dan coba lagi.');
            }
          }),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: w,
    builder: (_, child) {
      final played = w['played'], wins = w['victories'];
      return Panel('Profil Pemain', [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              height: 165,
              child: sprite('profil-peta', 129, 121, 367, 348, oval: true),
            ),
            portrait(w, 127),
            Positioned(
              bottom: 4,
              child: trim(
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 2,
                  ),
                  child: Text('Lv. ${w.level}', style: numberStyle),
                ),
                tint: const Color(0xff075798),
              ),
            ),
          ],
        ),
        label(
          w.nickname,
          style: titleStyle.copyWith(color: w['c'] == 1 ? sea : cream),
        ),
        gap,
        trim(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 3),
            child: label(w.title, style: numberStyle),
          ),
          tint: const Color(0xff68205e),
        ),
        gap,
        gauge(w['xp'] % 200 / 200, height: 15),
        Text(
          '${w['xp'] % 200} / 200 EXP • Rekor ${w['best']} kemenangan beruntun',
        ),
        gap,
        Row(
          children: [
            for (final (value, title) in [
              ('$played', 'Main'),
              ('$wins', 'Menang'),
              ('${played == 0 ? 0 : (100 * wins / played).round()}%', 'Rasio'),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: trim(
                    Column(
                      children: [
                        label(value, style: titleStyle),
                        Text(title),
                      ],
                    ),
                    radius: 16,
                  ),
                ),
              ),
          ],
        ),
        gap,
        const Text('Lencana', style: numberStyle),
        Row(
          children: [
            for (final (x, title, ok) in [
              (42, '3 tangga', w['climbs'] >= 3),
              (226, '1 juara', wins > 0),
              (409, '5 enam', w['sixes'] >= 5),
            ])
              Expanded(
                child: Column(
                  children: [
                    Opacity(
                      opacity: ok ? 1 : .32,
                      child: sprite(
                        'profil-peta',
                        x.toDouble(),
                        886,
                        179,
                        180,
                        oval: true,
                      ),
                    ),
                    label(title),
                  ],
                ),
              ),
          ],
        ),
        gap,
        GameButton('Ubah Profil', () => edit(context), icon: Icons.edit),
      ]);
    },
  );
}

class Inventory extends StatelessWidget {
  const Inventory(this.w, {super.key});
  final Wallet w;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: w,
    builder: (_, child) => Panel('Koleksi', [
      balance(w),
      gap,
      if (w.dice != w['d'])
        const Text(
          'Dadu Kraken sementara aktif. Pilih dadu lain untuk mengakhiri efek.',
        ),
      for (final id in [
        ...shopNames.keys.where((k) => k != 'card' && w.owns(k)),
        ...cosmetics.keys,
      ])
        Builder(
          builder: (ctx) {
            final item = cosmetics[id],
                owned = w.owns(id),
                on =
                    (id.startsWith('d') ? w.dice : w[id[0]]) ==
                    int.parse(id[1]);
            final toggle = on && item != null;
            final icons = {
              'f': Icons.shield,
              't': Icons.auto_awesome,
              'v': Icons.celebration,
              'c': Icons.palette,
              'j': Icons.workspace_premium,
              'e': Icons.emoji_emotions,
            };
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: trim(
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      if (id.startsWith('b'))
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: art(
                            scenes[int.parse(id[1])],
                            width: 35,
                            height: 42,
                            fit: BoxFit.cover,
                          ),
                        )
                      else if (id.startsWith('d'))
                        id == 'd0'
                            ? Image.asset(imagePath('dice/dadu-6'), width: 35)
                            : art('store/$id-6', width: 35)
                      else
                        Icon(
                          icons[id[0]] ?? Icons.casino,
                          color: gold,
                          size: 32,
                        ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item?.$1 ?? shopNames[id]!, style: strong),
                            Text(
                              item?.$2 ??
                                  (id.startsWith('b') ? 'Latar' : 'Dadu'),
                              style: const TextStyle(fontSize: 13, color: gold),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: !owned && item?.$3 == 0 || on && !toggle
                            ? null
                            : () async {
                                if (!owned &&
                                    !await confirm(
                                      ctx,
                                      'Beli kosmetik?',
                                      '${item!.$1} • ${item.$3} koin',
                                      'Beli',
                                    )) {
                                  return;
                                }
                                final ok = await w.use(
                                  toggle ? '${id[0]}0' : id,
                                );
                                if (!ok && ctx.mounted) {
                                  notice(
                                    ctx,
                                    'Saldo belum cukup atau item belum terbuka.',
                                  );
                                }
                              },
                        child: Text(
                          toggle
                              ? 'Lepas'
                              : on
                              ? 'Aktif'
                              : owned
                              ? 'Pakai'
                              : item?.$3 == 0
                              ? 'Juara'
                              : '${item?.$3} koin',
                          style: const TextStyle(color: cream),
                        ),
                      ),
                    ],
                  ),
                ),
                radius: 17,
              ),
            );
          },
        ),
    ]),
  );
}

class RankPanel extends StatefulWidget {
  const RankPanel(this.w, {super.key});
  final Wallet w;
  @override
  State<RankPanel> createState() => _RankState();
}

class _RankState extends State<RankPanel> {
  late Future<Json> request = load();
  Future<Json> load() async {
    final r = await ArenaApi.standings(widget.w.nickname);
    await widget.w.syncArena(r);
    return r;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: request,
    builder: (ctx, snap) {
      final data = snap.data, w = widget.w;
      return Panel('Rank Rimba', [
        SizedBox(
          width: 84,
          child: sprite('menu', 29, 635, 134, 134, oval: true),
        ),
        label('${metals[w.tier]} • ${ranks[w.tier]}', style: numberStyle),
        Text('${w['points']} poin • Menang +30, kalah −10'),
        gap,
        if (w.tier < 5) gauge(w['points'] % 150 / 150),
        ExpansionTile(
          title: const Text('Jenjang musim'),
          children: [
            for (int i = 0; i < ranks.length; i++)
              ListTile(
                dense: true,
                leading: Icon(
                  Icons.shield,
                  color: i == w.tier ? gold : Colors.grey,
                ),
                title: Text('${metals[i]} • ${ranks[i]}'),
                trailing: Text('${i * 150}'),
              ),
          ],
        ),
        const Text(
          'Cari Lawan, Tim dan Turnamen memberi poin. Musim berganti setiap bulan, waktu Jakarta.',
        ),
        if (data == null && !snap.hasError) const LinearProgressIndicator(),
        if (snap.hasError) ...[
          gap,
          const Text(
            'Arena belum tersambung. Poin terakhir tersimpan di perangkat.',
          ),
          GameButton('Coba lagi', () => setState(() => request = load())),
        ],
        if (data != null) ...[
          gap,
          Text('Musim ${data['month']} • ID ${data['id']}'),
          gap,
          const Text('Papan peringkat', style: numberStyle),
          if (data['best'].isEmpty) const Text('Belum ada hasil pertandingan.'),
          for (final (i, p) in (data['best'] as List).indexed)
            ListTile(
              dense: true,
              leading: Text('#${i + 1}', style: numberStyle),
              title: Text(p['name']),
              trailing: Text('${p['points']} poin'),
            ),
          gap,
          const Text('Piala mingguan', style: numberStyle),
          const Text('Pekan baru setiap Senin pukul 00.00 WIB.'),
          for (final c in data['cups'])
            ExpansionTile(
              title: Text('Pekan ${c['week']} • ${c['size']} peserta'),
              subtitle: Text(c['champion'] ?? 'Sedang berlangsung'),
              children: [
                for (final (i, round) in (c['rounds'] as List).indexed) ...[
                  Text('Ronde ${i + 1}', style: strong),
                  for (final g in round)
                    Text('${g['a']} vs ${g['b']} • ${g['winner'] ?? '…'}'),
                ],
              ],
            ),
        ],
      ]);
    },
  );
}

class Expedition extends StatefulWidget {
  const Expedition(this.wallet, {super.key});
  final Wallet wallet;
  @override
  State<Expedition> createState() => _MapState();
}

class _MapState extends State<Expedition> {
  late int selected = next;
  int get next =>
      [
        for (int i = 1; i <= 7; i++)
          if (widget.wallet['star$i'] == 0) i,
      ].firstOrNull ??
      7;
  @override
  Widget build(BuildContext context) {
    final mode = adventures[selected - 1];
    Widget node(int i) {
      final score = widget.wallet['star$i'], open = i <= next;
      return touch(
        chapters[i - 1],
        () {
          if (!open) {
            notice(
              context,
              'Menangkan bab sebelumnya untuk membuka lokasi ini.',
            );
            return;
          }
          setState(() => selected = i);
        },
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            trim(
              SizedBox.square(
                dimension: 38,
                child: Icon(
                  !open
                      ? Icons.lock
                      : score > 0
                      ? Icons.check_circle
                      : Icons.place,
                  color: cream,
                ),
              ),
              tint: selected == i
                  ? Colors.orange.shade900
                  : open
                  ? pine
                  : Colors.blueGrey.shade800,
            ),
            trim(
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                child: Column(
                  children: [
                    label(chapters[i - 1]),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int j = 0; j < 3; j++)
                          Icon(
                            j < score ? Icons.star : Icons.star_outline,
                            size: 16,
                            color: gold,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              radius: 13,
            ),
          ],
        ),
      );
    }

    return Panel('Ekspedisi Rimba', [
      AspectRatio(
        aspectRatio: .7,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Stack(
            fit: StackFit.expand,
            children: [
              FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: 625,
                  height: 945,
                  child: sprite('profil-peta', 628, 131, 625, 945),
                ),
              ),
              for (final (i, x, y) in [
                (1, -.80, .95),
                (2, .18, .025),
                (3, .69, -.86),
              ])
                Align(alignment: Alignment(x, y), child: node(i)),
            ],
          ),
        ),
      ),
      gap,
      Wrap(
        alignment: WrapAlignment.center,
        runSpacing: 8,
        spacing: 8,
        children: [for (int i = 4; i <= 7; i++) node(i)],
      ),
      gap,
      label('${chapters[selected - 1]} • ${mode.label}', style: numberStyle),
      Text(mode.info, textAlign: TextAlign.center),
      gap,
      const Text(
        'Menang untuk membuka bab berikutnya. Setiap bintang baru memberi 5 koin. Lebih sedikit lemparan, lebih banyak bintang.',
        textAlign: TextAlign.center,
      ),
      gap,
      GameButton(
        'Mainkan bab $selected',
        () => Navigator.pop(context, selected),
        icon: Icons.explore,
      ),
    ]);
  }
}
