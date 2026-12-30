import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../ads/ads.dart';
import '../../core/assets/art.dart';
import '../../multiplayer/api.dart';
import '../../multiplayer/arena.dart';
import 'dart:convert';
import '../../multiplayer/session.dart';
import '../../multiplayer/social.dart';
import '../../services/storage/settings.dart';
import '../../widgets/rimba.dart';
import '../gameplay/game.dart';
import '../main_menu/shop.dart';

class Lobby extends StatefulWidget {
  const Lobby(
    this.ads,
    this.textures, {
    super.key,
    this.createOnline,
    this.cup = false,
  });
  final bool cup;
  final Ads ads;
  final Textures textures;
  final Online Function()? createOnline;
  @override
  State<Lobby> createState() => _LobbyState();
}

class _LobbyState extends State<Lobby> with WidgetsBindingObserver {
  final name = TextEditingController(text: 'Pemain'),
      code = TextEditingController();
  final password = TextEditingController();
  bool create = true;
  int count = 2, size = 8;
  bool probing = false;
  Online? online;
  Social? social;
  bool reveal = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    name.text = widget.ads.sound.settings.wallet.nickname;
    if (widget.createOnline != null) {
      _init(false);
      return;
    }
    if (!widget.ads.config.origin.startsWith('https://')) {
      _init(false);
      return;
    }
    probing = true;
    _chooseServer();
  }

  Future<void> _chooseServer() async {
    bool? arena;
    try {
      final raw = await RoomVault().read();
      if (raw != null) arena = jsonDecode(raw)['origin'] == arenaOrigin;
    } catch (_) {}
    final useArena = arena ?? await ArenaApi.available();
    if (!mounted) return;
    probing = false;
    _init(useArena);
    setState(() {});
  }

  void _init(bool arena) {
    try {
      final o =
          widget.createOnline?.call() ??
          Online(
            arena ? ArenaApi() : HttpsApi(widget.ads.config.origin),
            RoomVault(),
          );
      online = o;
      o.charge = widget.ads.sound.settings.wallet.startRoom;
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
    if (o.hostPin == null) reveal = false;
    if (o.room != null && password.text.isNotEmpty) password.clear();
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
    if (state != AppLifecycleState.resumed && reveal) {
      setState(() => reveal = false);
    }
    if (state == AppLifecycleState.resumed) {
      online?.resume();
    } else if (state != AppLifecycleState.inactive) {
      reveal = false;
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
    password.dispose();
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
              keyboardType: max <= 8
                  ? TextInputType.number
                  : TextInputType.text,
              inputFormatters: max <= 8
                  ? [FilteringTextInputFormatter.digitsOnly]
                  : null,
              obscureText: max == 4,
              enableSuggestions: false,
              autocorrect: false,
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
    if (probing) {
      return const Jungle(
        Center(child: CircularProgressIndicator(color: gold)),
      );
    }
    final arena = o?.api is ArenaApi;
    void search(String kind) {
      if (!arena) {
        notice(context, 'Arena belum tersambung. Coba lagi nanti.');
        return;
      }
      o!.enter(
        'match',
        name.text.trim().isEmpty ? 'Pemain' : name.text,
        kind == 'team' ? 4 : 2,
        kind: kind,
        size: size,
      );
    }

    if (o != null && o.waiting > 0) {
      return Jungle(
        Panel('Turnamen Rimba', [
          Text(
            o.waitSize == 0
                ? 'Menunggu hasil pertandingan lain…'
                : 'Menunggu peserta • ${o.waiting}/${o.waitSize}',
          ),
          gap,
          const LinearProgressIndicator(),
          gap,
          GameButton(
            'Batalkan',
            o.pending ? null : () => o.cancelSearch(name.text),
          ),
        ]),
      );
    }
    if (r != null && r.public && r.status == 'lobby') {
      return Jungle(
        Panel('Mencari lawan', [
          const LinearProgressIndicator(),
          gap,
          Text('${r.members.length} dari ${r.capacity} pemain siap'),
          gap,
          for (final p in r.members) Text(p.name),
          if (o!.error.isNotEmpty) Text(o.error),
          GameButton(
            'Batalkan pencarian',
            o.can('leave') ? () => o.act('leave') : o.refresh,
          ),
        ]),
      );
    }
    if (widget.cup && r == null && o?.saved != true) {
      return Jungle(
        Panel('Turnamen Rimba', [
          Image.asset(trophy, height: 110),
          gap,
          const Text('Piala mingguan • Sistem gugur', style: strong),
          const Text(
            'Satu keikutsertaan per akun setiap pekan. Mulai saat bagan penuh. Kembali ke Turnamen setelah menang untuk mengikuti ronde selanjutnya.',
          ),
          gap,
          const Text('Juara mendapat 100 koin dan bingkai Mahkota.'),
          gap,
          field('Nama samaran', name, 24),
          gap,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final n in [8, 16, 32])
                ChoiceChip(
                  label: Text('$n'),
                  selected: n == size,
                  onSelected: (_) => setState(() => size = n),
                ),
            ],
          ),
          gap,
          GameButton(
            'Daftar / Lanjutkan',
            o?.pending == true ? null : () => search('cup'),
            icon: Icons.emoji_events,
          ),
          if (!arena) const Text('Arena belum tersambung.'),
          if (o?.error.isNotEmpty == true) Text(o!.error),
        ]),
      );
    }
    if (r != null && (r.status == 'playing' || r.status == 'finished')) {
      return Game(
        ads: widget.ads,
        textures: widget.textures,
        mode: Mode.online,
        initial: r.game!,
        online: o!,
        social: social,
      );
    }
    final wallet = widget.ads.sound.settings.wallet;
    if (r == null && o?.saved != true) {
      return Jungle(
        ListenableBuilder(
          listenable: wallet,
          builder: (_, child) => Panel('Main Online', [
            field('Nama samaran', name, 24),
            gap,
            GameButton(
              'Cari Lawan',
              o?.pending == true ? null : () => search('ranked'),
              icon: Icons.travel_explore,
            ),
            gap,
            GameButton(
              'Tim 2 vs 2',
              o?.pending == true ? null : () => search('team'),
              icon: Icons.groups,
              skin: 'tombol-sekunder',
            ),
            const Text(
              'Gratis • Tanpa kode • Poin musim',
              textAlign: TextAlign.center,
            ),
            if (!arena && o != null && widget.createOnline == null)
              const Text(
                'Arena belum tersambung. Room teman tetap tersedia.',
                textAlign: TextAlign.center,
              ),
            const Divider(),
            balance(wallet),
            gap,
            Row(
              children: [
                for (final make in [true, false])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: GameButton(
                        make ? 'Buat Room' : 'Join Room',
                        o?.pending == true
                            ? null
                            : () => setState(() {
                                create = make;
                                password.clear();
                              }),
                        skin: make == create
                            ? 'tombol-utama'
                            : 'tombol-sekunder',
                        icon: make ? Icons.add : Icons.login,
                      ),
                    ),
                  ),
              ],
            ),
            gap,

            if (create) ...[
              const Text('Kode 8 digit otomatis • Teman gabung gratis'),
              gap,
              playerCount(count, (n) => setState(() => count = n)),
            ] else
              field('Kode room • 8 digit', code, 8),
            gap,
            field('Sandi • 1–4 digit', password, 4),
            gap,
            if (create && wallet.cards == 0)
              const Text(
                'Wajib punya 1 Room Card',
                style: TextStyle(color: gold),
                textAlign: TextAlign.center,
              ),
            if (o == null) ...[
              gap,
              const Text(
                'Server belum dikonfigurasi. Room Card tetap aman.',
                style: TextStyle(color: gold),
                textAlign: TextAlign.center,
              ),
            ],
            if (o != null && o.error.isNotEmpty)
              Text(o.error, textAlign: TextAlign.center),
            gap,
            AnimatedOpacity(
              duration: const Duration(milliseconds: 100),
              opacity: o == null || o.pending || (create && wallet.cards < 1)
                  ? 0.55
                  : 1,
              child: GameButton(
                create ? 'Buat • 1 Room Card' : 'Gabung',
                o == null || o.pending || (create && wallet.cards < 1)
                    ? null
                    : () => o.enter(
                        create ? 'create' : 'join',
                        name.text.trim().isEmpty ? 'Pemain' : name.text,
                        count,
                        code: code.text,
                        password: password.text,
                      ),
                icon: o == null || (create && wallet.cards < 1)
                    ? Icons.lock_outline_rounded
                    : null,
              ),
            ),
            if (o?.pending == true) const LinearProgressIndicator(),
            gap,
            ShopLinks(widget.ads),
          ]),
        ),
      );
    }
    if (o == null) return const SizedBox.shrink();
    return Jungle(
      Panel(r == null ? 'Main Online' : 'Ruang Online', [
        if (o.error.isNotEmpty) ...[
          Text(o.error, textAlign: TextAlign.center),
          gap,
        ],
        if (r != null) ...[
          if (!r.public)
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
          if (o.hostPin != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  reveal ? 'Sandi  ${o.hostPin}' : 'Sandi  ••••',
                  style: strong,
                ),
                IconButton(
                  tooltip: reveal ? 'Sembunyikan sandi' : 'Lihat sandi',
                  icon: Icon(
                    reveal ? Icons.visibility_off : Icons.visibility,
                    color: gold,
                  ),
                  onPressed: () => setState(() => reveal = !reveal),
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
                      r.owner && r.status == 'lobby'
                          ? 'Room akan ditutup untuk semua pemain.'
                          : 'Anda akan meninggalkan ruang ini.',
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
