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
  bool create = true, friends = false;
  bool _wasInRoom = false;
  bool _confirming = false;
  int count = 2, size = 8;
  bool probing = false;
  Online? online;
  Social? social;
  bool reveal = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.ads.sound.settings.addListener(_voicePermission);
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
      friends = o.api is! ArenaApi;
      o.charge = widget.ads.sound.settings.wallet.startRoom;
      social = Social(o)..addListener(_sound);
      o.addListener(_updated);
      o.restore();
    } on FormatException {
      friends = true;
    }
  }

  Future<void> _retryArena() async {
    if (probing || online?.saved == true || online?.pending == true) return;
    setState(() => probing = true);
    final available = await ArenaApi.available();
    if (!mounted) return;
    if (available) {
      online?.removeListener(_updated);
      social?.dispose();
      online?.dispose();
      _init(true);
    } else {
      notice(context, 'Arena masih belum tersambung.');
    }
    setState(() => probing = false);
  }

  Widget _counter(Widget icon, String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0x66001916),
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: gold.withValues(alpha: .55)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox.square(dimension: 25, child: icon),
        const SizedBox(width: 7),
        Flexible(child: label(value, style: strong.copyWith(fontSize: 16))),
      ],
    ),
  );

  void _voicePermission() {
    if (!widget.ads.sound.settings.roomVoice &&
        (social?.speaking == true || social?.joining == true)) {
      social!.leave();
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
    if (o.room?.status == 'closed') {
      final started = o.room!.game != null;
      o.error = started
          ? 'Seorang pemain keluar. Permainan berakhir dan room ditutup.'
          : 'Room sudah ditutup.';
      o.forget(keepError: true);
      return;
    }
    if (o.room == null && _wasInRoom) {
      // Tutup juga dialog emote, pengaturan, atau konfirmasi yang masih terbuka.
      final route = ModalRoute.of(context);
      if (route != null && route.isActive && !route.isCurrent) {
        Navigator.of(context).popUntil((r) => r == route);
      }
    }
    _wasInRoom = o.room != null;
    if (o.hostPin == null) reveal = false;
    if (o.room != null && password.text.isNotEmpty) password.clear();
    if (o.room == null ||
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
    widget.ads.sound.settings.removeListener(_voicePermission);
    online?.removeListener(_updated);
    social?.dispose();
    online?.dispose();
    name.dispose();
    code.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _leaveLobby() async {
    final o = online;
    final room = o?.room;
    if (room == null || o == null || _confirming || !o.can('leave')) return;
    _confirming = true;
    final ok = await confirm(
      context,
      'Keluar ruang?',
      room.owner
          ? 'Room akan ditutup untuk semua pemain. Room Card belum dipakai.'
          : 'Kamu akan meninggalkan lobi ini.',
      'Keluar',
    );
    _confirming = false;
    if (ok &&
        mounted &&
        o.room?.code == room.code &&
        o.room?.status == 'lobby') {
      await o.act('leave');
    }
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
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && o.can('leave') && o.room?.status == 'lobby') {
            o.act('leave');
          }
        },
        child: Jungle(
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
          ], close: false),
        ),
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
      final pending = o?.pending == true;
      void select(bool private) {
        if (friends == private || pending) return;
        FocusScope.of(context).unfocus();
        setState(() {
          friends = private;
          password.clear();
          if (o != null) o.error = '';
        });
      }

      return PopScope(
        canPop: !pending,
        child: Jungle(
          ListenableBuilder(
            listenable: wallet,
            builder: (_, child) => Panel('Main Online', [
              Row(
                children: [
                  Expanded(
                    child: _counter(
                      const Icon(Icons.monetization_on_rounded, color: gold),
                      '${wallet.coins} koin',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _counter(
                      art('store/card', width: 25),
                      '${wallet.cards} Room Card',
                    ),
                  ),
                ],
              ),
              gap,
              field('Nama samaran', name, 24),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (final private in [false, true])
                    Expanded(
                      child: Semantics(
                        selected: friends == private,
                        child: Press(
                          enabled: !pending,
                          child: TextButton(
                            onPressed: pending ? null : () => select(private),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              foregroundColor: friends == private
                                  ? gold
                                  : cream,
                              backgroundColor: friends == private
                                  ? Colors.black26
                                  : null,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Container(
                              alignment: Alignment.center,
                              height: 48,
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: friends == private
                                        ? gold
                                        : Colors.white24,
                                    width: friends == private ? 3 : 1,
                                  ),
                                ),
                              ),
                              child: label(
                                private ? 'Room Teman' : 'Arena',
                                style: numberStyle.copyWith(
                                  color: friends == private ? gold : cream,
                                  fontSize: 19,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (o == null)
                const Text(
                  'Server belum dikonfigurasi. Room Card tetap aman.',
                  style: TextStyle(color: gold),
                  textAlign: TextAlign.center,
                )
              else if (o.error.isNotEmpty)
                Text(
                  o.error,
                  style: const TextStyle(color: gold),
                  textAlign: TextAlign.center,
                ),
              if (o == null || o.error.isNotEmpty) gap,
              if (!friends) ...[
                if (arena) ...[
                  SizedBox(
                    width: 102,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: avatar(0, 54),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: avatar(1, 54),
                        ),
                      ],
                    ),
                  ),
                  gap,
                  const Text(
                    'Gratis • Tanpa kode atau Room Card',
                    textAlign: TextAlign.center,
                  ),
                  gap,
                  GameButton(
                    'Cari Lawan',
                    pending ? null : () => search('ranked'),
                    icon: Icons.travel_explore,
                  ),
                  gap,
                  GameButton(
                    'Tim 2 vs 2',
                    pending ? null : () => search('team'),
                    icon: Icons.groups,
                    skin: 'tombol-sekunder',
                  ),
                ] else if (o != null) ...[
                  const Text(
                    'Arena belum tersambung. Kamu masih bisa bermain di Room Teman.',
                    textAlign: TextAlign.center,
                  ),
                  gap,
                  GameButton(
                    'Coba lagi',
                    pending ? null : _retryArena,
                    icon: Icons.refresh,
                  ),
                ],
              ] else ...[
                Row(
                  children: [
                    for (final make in [true, false])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Semantics(
                            selected: make == create,
                            child: GameButton(
                              make ? 'Buat Room' : 'Join Room',
                              pending
                                  ? null
                                  : () => setState(() {
                                      if (create != make) password.clear();
                                      create = make;
                                      if (o != null) o.error = '';
                                    }),
                              skin: make == create
                                  ? 'tombol-utama'
                                  : 'tombol-sekunder',
                              icon: make ? Icons.add : Icons.login,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                gap,
                if (create) ...[
                  const Text(
                    'Kode 8 digit otomatis • Teman gabung gratis',
                    textAlign: TextAlign.center,
                  ),
                  gap,
                  playerCount(count, (n) => setState(() => count = n)),
                ] else
                  field('Kode room • 8 digit', code, 8),
                gap,
                field('Sandi • 1–4 digit', password, 4),
                gap,
                if (create) ...[
                  Text(
                    wallet.cards == 0
                        ? 'Wajib punya 1 Room Card'
                        : 'Room Card dipakai saat permainan dimulai.',
                    style: const TextStyle(color: gold),
                    textAlign: TextAlign.center,
                  ),
                  gap,
                ],
                Opacity(
                  opacity: o == null || pending || (create && wallet.cards < 1)
                      ? .55
                      : 1,
                  child: GameButton(
                    create ? 'Buat • 1 Room Card' : 'Gabung',
                    o == null || pending || (create && wallet.cards < 1)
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
                if (create) ...[gap, ShopLinks(widget.ads)],
              ],
              if (pending) const LinearProgressIndicator(),
            ], close: !pending),
          ),
        ),
      );
    }
    if (o == null) return const SizedBox.shrink();
    return PopScope(
      canPop: r == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leaveLobby();
      },
      child: Jungle(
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
                      style: numberStyle.copyWith(
                        fontSize: 30,
                        letterSpacing: 2,
                      ),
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
                GameButton(
                  'Mulai',
                  o.can('start') ? () => o.act('start') : null,
                ),
              ],
            ] else
              Text(r.reason),
            gap,
            GameButton(
              'Keluar ruang',
              o.can('leave') ? _leaveLobby : null,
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
        ], close: r == null),
      ),
    );
  }
}
