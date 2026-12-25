import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../ads/ads.dart';
import '../../core/assets/art.dart';
import '../../multiplayer/api.dart';
import '../../multiplayer/session.dart';
import '../../multiplayer/social.dart';
import '../../services/storage/settings.dart';
import '../../widgets/rimba.dart';
import '../gameplay/game.dart';

class Lobby extends StatefulWidget {
  const Lobby(this.ads, this.textures, {super.key, this.createOnline});
  final Ads ads;
  final Textures textures;
  final Online Function()? createOnline;
  @override
  State<Lobby> createState() => _LobbyState();
}

class _LobbyState extends State<Lobby> with WidgetsBindingObserver {
  final name = TextEditingController(text: 'Pemain'),
      code = TextEditingController();
  int count = 2;
  Online? online;
  Social? social;
  bool get adult => widget.ads.sound.settings.adult == true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    try {
      final o =
          widget.createOnline?.call() ??
          Online(HttpsApi(widget.ads.config.origin), RoomVault());
      online = o;
      social = Social(o)..addListener(_sound);
      o.addListener(_updated);
      o.restore();
    } on FormatException {
      /* Tanpa origin, mode lokal tetap tersedia. */
    }
  }

  void _sound() {
    final sound = widget.ads.sound;
    sound.voice = social!.speaking || social!.joining;
    sound.sync();
  }

  void _updated() {
    if (!mounted) return;
    final o = online!;
    if (o.room == null ||
        o.room?.status == 'closed' ||
        o.room?.status == 'lobby' ||
        o.room?.status == 'finished') {
      social!.stop();
    } else if (o.active && o.connected) {
      social!.start();
    }
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      online?.resume();
    } else if (state != AppLifecycleState.inactive) {
      social?.stop();
      online?.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    online?.removeListener(_updated);
    social?.dispose();
    online?.dispose();
    name.dispose();
    code.dispose();
    super.dispose();
  }

  Widget field(String title, TextEditingController edit, int max) => Builder(
    builder: (context) => Focus(
      child: Builder(
        builder: (ctx) => frame(
          Focus.of(ctx).hasFocus ? 'input-fokus' : 'input-biasa',
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            child: TextField(
              controller: edit,
              maxLength: max,
              textCapitalization: max == 10
                  ? TextCapitalization.characters
                  : TextCapitalization.words,
              decoration: InputDecoration(
                labelText: title,
                counterText: '',
                border: InputBorder.none,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final o = online, r = o?.room;
    if (o == null) {
      return Jungle(
        Panel('Main Online', [
          const Text(
            'Alamat server permainan belum dikonfigurasi. Mode komputer dan satu HP tetap tersedia.',
            textAlign: TextAlign.center,
          ),
          gap,
          GameButton('Menu Utama', () => Navigator.pop(context)),
        ]),
      );
    }
    if (r != null && (r.status == 'playing' || r.status == 'finished')) {
      return Game(
        ads: widget.ads,
        textures: widget.textures,
        mode: Mode.online,
        initial: r.game!,
        online: o,
        social: social,
      );
    }
    VoidCallback? enter(String op) => o.pending
        ? null
        : () => o.enter(
            op,
            adult ? name.text : 'Pemain',
            count,
            code: code.text.trim().toUpperCase(),
          );
    return Jungle(
      Panel(r == null ? 'Main Online' : 'Ruang Online', [
        if (o.error.isNotEmpty) ...[
          Text(o.error, textAlign: TextAlign.center),
          gap,
        ],
        if (r == null && !o.saved) ...[
          if (adult) field('Nama pemain', name, 24),
          const Text(
            'Gunakan nama samaran. Jangan bagikan informasi pribadi.',
            textAlign: TextAlign.center,
          ),
          gap,
          playerCount(count, (n) => setState(() => count = n)),
          gap,
          GameButton('Buat ruang', enter('create'), icon: Icons.add),
          gap,
          GameButton(
            'Cari lawan',
            enter('match'),
            skin: 'tombol-sekunder',
            icon: Icons.public,
          ),
          gap,
          field('Kode ruang', code, 10),
          GameButton('Gabung ruang', enter('join')),
        ],
        if (r != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: label(
                  r.code,
                  style: numberStyle.copyWith(fontSize: 30, letterSpacing: 2),
                ),
              ),
              toolButton(
                'Salin kode',
                Stack(
                  alignment: Alignment.center,
                  children: [
                    art('popup/tombol-salin', width: 40),
                    const Icon(Icons.copy, size: 20),
                  ],
                ),
                () {
                  Clipboard.setData(ClipboardData(text: r.code));
                  notice(context, 'Kode ruang disalin.');
                },
              ),
            ],
          ),
          Text('${r.members.length} dari ${r.capacity} pemain'),
          for (final p in r.members)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: frame(
                'kartu-status',
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      avatar(p.seat, 32),
                      Expanded(
                        child: Text(
                          '${p.name}${p.seat == r.seat ? ' (Kamu)' : ''}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(p.ready ? 'Siap' : 'Menunggu'),
                    ],
                  ),
                ),
              ),
            ),
          if (r.status == 'lobby') ...[
            gap,
            GameButton(
              r.me.ready ? 'Batalkan siap' : 'Siap bermain',
              o.can('ready') ? () => o.act('ready') : null,
            ),
            if (r.owner) ...[
              gap,
              GameButton('Mulai', o.can('start') ? () => o.act('start') : null),
            ],
          ] else
            Text(r.reason),
          gap,
          GameButton(
            'Keluar ruang',
            o.can('leave')
                ? () async {
                    if (await confirm(
                      context,
                      'Keluar ruang?',
                      'Anda akan meninggalkan ruang ini.',
                      'Keluar',
                    )) {
                      social?.stop();
                      await o.act('leave');
                    }
                  }
                : null,
            skin: 'tombol-peringatan',
          ),
        ],
        if (o.saved && !o.connected && !o.pending) ...[
          gap,
          GameButton('Sambungkan kembali', o.refresh),
          gap,
          GameButton('Lupakan sesi', o.forget, skin: 'tombol-peringatan'),
        ],
        if (o.pending) const LinearProgressIndicator(),
      ]),
    );
  }
}
