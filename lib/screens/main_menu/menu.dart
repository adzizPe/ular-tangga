import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../ads/ads.dart';
import '../../core/assets/art.dart';
import '../../game/models/match_state.dart';
import '../../services/storage/settings.dart';
import '../../services/storage/attendance.dart';
import 'attendance_panel.dart';
import '../../widgets/rimba.dart';
import '../settings/preferences.dart';
import '../gameplay/game.dart';
import '../online_lobby/lobby.dart';

class Menu extends StatefulWidget {
  const Menu(this.ads, this.textures, {super.key});
  final Ads ads;
  final Textures textures;
  @override
  State<Menu> createState() => _MenuState();
}

class _MenuState extends State<Menu> {
  Ads get ads => widget.ads;
  Settings get s => ads.sound.settings;
  bool busy = false;
  late final attendance = Attendance(s.db);
  late final AppLifecycleListener lifecycle;
  bool recording = false;

  @override
  void initState() {
    super.initState();
    ads.menu = true;
    lifecycle = AppLifecycleListener(onResume: _visit);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _visit();
      // Persiapkan papan setelah menu interaktif. Coba lagi saat dipilih.
      if (!widget.textures.ready) {
        unawaited(
          widget.textures.load(s.wallet['d']).catchError((Object _) {}),
        );
      }
      unawaited(
        precacheImage(
          const ResizeImage(AssetImage(sheet), width: 384),
          context,
        ),
      );
    });
  }

  @override
  void dispose() {
    lifecycle.dispose();
    super.dispose();
  }

  Future<void> _calendar() => _open(
    () => dialog(
      context,
      AttendancePanel(attendance, coins: s.wallet['coinDay']),
    ),
  );

  Future<void> _visit({bool tapped = false}) async {
    if (!mounted || busy || recording || !ads.foreground) return;
    final today = DateTime.now();
    recording = true;
    await s.wallet.dailyCoins(today);
    recording = false;
    if (!mounted || busy || !ads.foreground) return;
    var show = tapped;
    if (attendance.canRecord(today)) {
      recording = true;
      try {
        show = await attendance.record(today) || show;
      } catch (_) {
        if (mounted) {
          notice(
            context,
            'Absensi belum tersimpan. Ketuk kalender untuk mencoba lagi.',
          );
        }
        show = false;
      } finally {
        recording = false;
      }
    }
    if (!mounted || busy || !ads.foreground) return;
    if (attendance.earned && s.wallet['day14'] == 0) {
      final ok = await s.wallet.attendanceBonus();
      if (!mounted || busy) return;
      if (!ok && s.wallet['day14'] == 0) {
        notice(
          context,
          'Hadiah belum tersimpan. Buka kalender untuk mencoba lagi.',
        );
        return;
      }
    }
    if (show) {
      await _calendar();
    } else {
      ads.consent();
    }
  }

  Future<void> _open(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      ads.menu = false;
    });
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          ads.menu = true;
        });
        _visit();
      }
    }
  }

  Future<void> _mode(Mode mode, {bool resume = false}) async {
    try {
      final skin = s.wallet['d'];
      if (!widget.textures.readyFor(skin)) {
        await widget.textures.load(skin);
      }
    } catch (_) {
      if (mounted) {
        notice(context, 'Papan belum siap. Ketuk lagi untuk mencoba.');
      }
      return;
    }
    if (!mounted) return;
    if (mode == Mode.online) {
      if (!mounted) return;
      await Navigator.push(
        context,
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 60),
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, a, b) =>
              Builder(builder: (_) => Lobby(ads, widget.textures)),
        ),
      );
      return;
    }
    final saved = s.load(mode);
    MatchState? state;
    if (resume && saved != null) {
      state = saved;
    } else {
      int count = saved?.positions.length ?? 2;
      state = await dialog<MatchState>(
        context,
        StatefulBuilder(
          builder: (ctx, refresh) => Panel(
            mode == Mode.cpu ? 'Vs Komputer' : 'Satu HP',
            [
              playerCount(count, (n) => refresh(() => count = n)),
              if (mode == Mode.cpu) ...[
                gap,
                Text(
                  'Kamu melawan ${count - 1} komputer',
                  textAlign: TextAlign.center,
                ),
              ],
              if (saved != null && saved.rolls > 0 && saved.winner == null) ...[
                gap,
                GameButton(
                  'Lanjutkan • ${saved.positions.length} pemain',
                  () => Navigator.pop(ctx, saved),
                  icon: Icons.play_arrow,
                ),
              ],
              gap,
              GameButton(
                'Mulai baru',
                () async {
                  if (saved != null &&
                      saved.rolls > 0 &&
                      saved.winner == null &&
                      !await confirm(
                        ctx,
                        'Mulai baru?',
                        'Progres mode ini akan diganti.',
                        'Mulai',
                      )) {
                    return;
                  }
                  if (ctx.mounted) Navigator.pop(ctx, MatchState.start(count));
                },
                skin: 'tombol-sekunder',
                icon: Icons.casino,
              ),
            ],
          ),
        ),
      );
    }
    if (!mounted || state == null) return;
    unawaited(
      s.save(mode, state).then((ok) {
        if (!ok && mounted) notice(context, 'Progres belum tersimpan.');
      }),
    );
    ads.policy.newMatch();
    ads.preload();
    final game = state;
    await Navigator.push(
      context,
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 60),
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, a, b) => Builder(
          builder: (_) => Game(
            ads: ads,
            textures: widget.textures,
            mode: mode,
            initial: game,
          ),
        ),
      ),
    );
  }

  Future<void> _status() => _open(
    () => dialog(
      context,
      ListenableBuilder(
        listenable: Listenable.merge([ads, ads.diagnostics]),
        builder: (ctx, _) => Panel('Status iklan', [
          Center(
            child: Text(
              ads.production
                  ? 'AdMob • Unit produksi'
                  : ads.config.banner.isEmpty
                  ? 'Unit belum diatur'
                  : 'Unit uji / konfigurasi lain',
              style: strong.copyWith(color: gold),
            ),
          ),
          gap,
          Text(ads.sdkStatus, textAlign: TextAlign.center),
          for (final (key, id) in [
            ('Banner', ads.config.banner),
            ('Interstisial', ads.config.interstitial),
            ('Video', ads.config.rewarded),
          ]) ...[
            gap,
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: label(
                            key,
                            style: strong.copyWith(color: gold),
                          ),
                        ),
                      ),
                      Text(
                        id.split('/').last,
                        style: strong.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                  Text(ads.status(key)),
                  Text(
                    'Tayangan sesi ini  •  ${ads.impressions(key)}',
                    style: const TextStyle(fontSize: 13, color: cream),
                  ),
                ],
              ),
            ),
          ],
          gap,
          Text(
            ads.checkMessage.isEmpty
                ? 'Video hanya diputar dari Misi. Tayangan dihitung oleh SDK Google.'
                : ads.checkMessage,
            textAlign: TextAlign.center,
          ),
          gap,
          GameButton(
            'Periksa lagi',
            ads.checking ? null : ads.recheck,
            icon: Icons.refresh_rounded,
          ),
        ]),
      ),
    ),
  );

  Widget _tournament() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    child: Press(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: gold, width: 2),
          gradient: const LinearGradient(
            colors: [Color(0xff341848), Color(0xff83366c), Color(0xff40193d)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black45,
              offset: Offset(0, 3),
              blurRadius: 3,
            ),
          ],
        ),
        child: TextButton(
          style: TextButton.styleFrom(
            foregroundColor: cream,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            minimumSize: const Size(48, 48),
          ),
          onPressed: () => _open(
            () => dialog(
              context,
              Builder(
                builder: (ctx) => Panel('Turnamen Rimba', [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        height: 155,
                        decoration: const BoxDecoration(
                          gradient: RadialGradient(
                            colors: [Color(0xffba8c31), Colors.transparent],
                          ),
                        ),
                      ),
                      for (final side in [-1, 1])
                        Align(
                          alignment: Alignment(.74 * side, 0),
                          child: const Icon(
                            Icons.auto_awesome,
                            color: gold,
                            size: 26,
                          ),
                        ),
                      Image.asset(trophy, height: 132, cacheHeight: 360),
                    ],
                  ),
                  Center(
                    child: Text(
                      'Akan datang',
                      style: titleStyle.copyWith(color: gold, fontSize: 24),
                    ),
                  ),
                  gap,
                  const Text(
                    'Siapa yang akan mengangkat piala rimba? Sambil menunggu turnamen dibuka, ajak temanmu berlatih di Main Online.',
                    textAlign: TextAlign.center,
                  ),
                  gap,
                  GameButton('Kembali ke menu', () => Navigator.pop(ctx)),
                ]),
              ),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.emoji_events_rounded, color: gold, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: label(
                  'Turnamen',
                  style: titleStyle.copyWith(fontSize: 21),
                ),
              ),
              const SizedBox(width: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: gold,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Text(
                    'Akan datang',
                    textScaler: TextScaler.noScaling,
                    style: strong.copyWith(fontSize: 12, color: pine),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _tools() {
    final on = s.music || s.effects;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final (key, title, action) in <(String, String, VoidCallback)>[
          (
            'pengaturan',
            'Pengaturan',
            () => _open(() => dialog(context, Preferences(ads, inMenu: true))),
          ),
          (
            on ? 'suara-aktif' : 'suara-mati',
            'Suara',
            () {
              s.change('music', !on);
              s.change('effects', !on);
            },
          ),
          ('bantuan', 'Bantuan', () => _open(() => help(context, ads: ads))),
        ])
          Flexible(
            child: SizedBox(
              width: 84,
              child: Semantics(
                button: true,
                label: key.startsWith('suara')
                    ? (on ? 'Matikan suara' : 'Nyalakan suara')
                    : title,
                excludeSemantics: true,
                onTap: action,
                child: Press(
                  enabled: true,
                  child: InkWell(
                    onTap: action,
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          art('icons/tombol-$key', height: 48),
                          SizedBox(
                            height: 20,
                            child: label(
                              title,
                              style: strong.copyWith(
                                fontSize: 14,
                                shadows: [
                                  const Shadow(
                                    color: Colors.black,
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Jungle(
    ListenableBuilder(
      listenable: Listenable.merge([ads, s]),
      builder: (context, _) {
        final saved = s.load(s.recent),
            show = saved != null && saved.winner == null && saved.rolls > 0;
        return LayoutBuilder(
          builder: (context, c) {
            final width = c.maxWidth;
            final wide = width > c.maxHeight * 1.22;
            final buttons = Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (show)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 3, 8, 6),
                    child: GameButton(
                      'Lanjutkan • ${s.recent == Mode.cpu ? 'Komputer' : 'Satu HP'}',
                      () => _open(() => _mode(s.recent, resume: true)),
                      icon: Icons.play_arrow,
                      skin: 'tombol-sekunder',
                    ),
                  ),
                for (final (mode, key, title) in [
                  (Mode.cpu, 'komputer', 'Vs Komputer'),
                  (Mode.online, 'online', 'Main Online'),
                  (Mode.local, 'satu-hp', 'Satu HP'),
                ])
                  _CarvedButton(key, title, () => _open(() => _mode(mode))),
                const SizedBox(height: 8),
                _tournament(),
                _tools(),
              ],
            );
            final hero = Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 44),
                  child: GestureDetector(
                    key: const ValueKey('ad-status'),
                    behavior: HitTestBehavior.opaque,
                    onLongPress: _status,
                    child: art(
                      'mainmenu/judul-ular-tangga',
                      height: min(76, c.maxHeight * .09),
                      label: 'Ular Tangga',
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: FractionallySizedBox(
                      widthFactor: .72,
                      child: art('mainmenu/ilustrasi-menu'),
                    ),
                  ),
                ),
              ],
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: LayoutBuilder(
                          builder: (_, box) {
                            final w = min(
                              wide ? width * .44 : box.maxWidth,
                              min(
                                350.0,
                                max(
                                  224.0,
                                  (box.maxHeight - (show ? 216 : 156)) *
                                      (wide ? 1.4 : .82),
                                ),
                              ),
                            );
                            final choices = SizedBox(width: w, child: buttons);
                            if (wide) {
                              return Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 490,
                                      ),
                                      child: hero,
                                    ),
                                  ),
                                  SingleChildScrollView(child: choices),
                                ],
                              );
                            }
                            final height = max(
                              box.maxHeight,
                              max(92.0, min(76.0, c.maxHeight * .09) + 14) +
                                  w * 184 / 820 * 3 +
                                  152 +
                                  (show ? 64 : 0),
                            );
                            return Center(
                              child: SingleChildScrollView(
                                child: SizedBox(
                                  width: min(510.0, width),
                                  height: height,
                                  child: Column(
                                    children: [
                                      Expanded(child: hero),
                                      const SizedBox(height: 6),
                                      choices,
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    if (width >= 320 &&
                        c.maxHeight >= 320 &&
                        ads.config.banner.isNotEmpty)
                      SizedBox(
                        height: 114,
                        child: ads.allowMenu
                            ? MenuBanner(
                                ads,
                                width.floor(),
                                key: ValueKey(width.floor()),
                              )
                            : null,
                      ),
                  ],
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: CalendarButton(
                    attendance.count,
                    () => _visit(tapped: true),
                  ),
                ),
              ],
            );
          },
        );
      },
    ),
  );
}

class _CarvedButton extends StatefulWidget {
  const _CarvedButton(this.asset, this.title, this.onTap);
  final String asset, title;
  final VoidCallback onTap;
  @override
  State<_CarvedButton> createState() => _CarvedButtonState();
}

class _CarvedButtonState extends State<_CarvedButton> {
  bool pressed = false;
  @override
  Widget build(BuildContext context) => (Costume.of(context)?.scene ?? 0) > 0
      ? AspectRatio(
          aspectRatio: 820 / 184,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: GameButton(
              widget.title,
              widget.onTap,
              icon: switch (widget.asset) {
                'komputer' => Icons.smart_toy_rounded,
                'online' => Icons.public,
                _ => Icons.groups,
              },
              skin: widget.asset == 'online'
                  ? 'tombol-sekunder'
                  : 'tombol-utama',
            ),
          ),
        )
      : Semantics(
          button: true,
          label: widget.title,
          child: Press(
            enabled: true,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (v) {
                if (mounted) setState(() => pressed = v);
              },
              borderRadius: BorderRadius.circular(50),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: AspectRatio(
                  aspectRatio: 820 / 184,
                  child: art(
                    'buttons/tombol-${widget.asset}-gaya-ukir${pressed ? '-tekan' : ''}',
                  ),
                ),
              ),
            ),
          ),
        );
}
