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
  bool askedAge = false;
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
        unawaited(widget.textures.load().catchError((Object _) {}));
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

  Future<void> _calendar() =>
      _open(() => dialog(context, AttendancePanel(attendance)));

  Future<void> _visit({bool tapped = false}) async {
    if (!mounted || busy || recording || !ads.foreground) return;
    final today = DateTime.now();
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
    if (show) {
      await _calendar();
    } else if (!askedAge && s.adult == null && ads.config.banner.isNotEmpty) {
      askedAge = true;
      await _open(() => ageScreen(context, ads));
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
    if (mode == Mode.online && ads.config.origin.isEmpty) {
      final choice = await dialog<Mode>(context, const _OnlinePreview());
      if (mounted && choice != null) await _mode(choice);
      return;
    }
    try {
      if (!widget.textures.ready) await widget.textures.load();
    } catch (_) {
      if (mounted) {
        notice(context, 'Papan belum siap. Ketuk lagi untuk mencoba.');
      }
      return;
    }
    if (!mounted) return;
    if (mode == Mode.online) {
      if (s.adult == null) await ageScreen(context, ads);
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
    } else if (mode == Mode.local ||
        saved != null && saved.rolls > 0 && saved.winner == null) {
      int count = saved?.positions.length ?? 2;
      state = await dialog<MatchState>(
        context,
        StatefulBuilder(
          builder: (ctx, refresh) => Panel(
            mode == Mode.cpu ? 'Vs Komputer' : 'Satu HP',
            [
              if (mode == Mode.local)
                playerCount(count, (n) => refresh(() => count = n)),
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
    } else {
      state = MatchState.start(2);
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
                _tools(),
              ],
            );
            final hero = Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 44),
                  child: art(
                    'mainmenu/judul-ular-tangga',
                    height: min(105, c.maxHeight * .112),
                    label: 'Ular Tangga',
                  ),
                ),
                Expanded(child: art('mainmenu/ilustrasi-menu')),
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
                                450.0,
                                max(
                                  224.0,
                                  (box.maxHeight - (show ? 140 : 82)) *
                                      (wide ? 1.45 : .91),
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
                              100 + w * 184 / 820 * 3 + 86 + (show ? 64 : 0),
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
                    if (ads.allowMenu && width >= 320 && c.maxHeight >= 320)
                      MenuBanner(
                        ads,
                        width.floor(),
                        key: ValueKey(width.floor()),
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
                if (attendance.earned)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: toolButton(
                      'Penjaga Rimba',
                      const RangerMedal(),
                      _calendar,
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
  Widget build(BuildContext context) => Semantics(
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

class _OnlinePreview extends StatelessWidget {
  const _OnlinePreview();
  @override
  Widget build(BuildContext context) => Panel('Main Online', [
    SizedBox(
      height: 100,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(Icons.public_rounded, size: 98, color: Color(0x667cd9b0)),
          const Positioned(
            top: 8,
            right: 14,
            child: Icon(Icons.auto_awesome, color: gold, size: 20),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.rotate(angle: -.13, child: avatar(0, 76)),
              const SizedBox(width: 36),
              Transform.rotate(angle: .13, child: avatar(2, 76)),
            ],
          ),
          Positioned(
            bottom: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: pine,
                border: Border.all(color: gold, width: 2),
              ),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.hourglass_top_rounded, color: gold, size: 24),
              ),
            ),
          ),
        ],
      ),
    ),
    gap,
    label(
      'Belum tersedia',
      style: titleStyle.copyWith(color: gold, fontSize: 25),
    ),
    gap,
    const Text(
      'Sambil menunggu, tantang komputer atau ajak teman bermain bergantian di satu HP.',
      textAlign: TextAlign.center,
    ),
    const SizedBox(height: 18),
    GameButton(
      'Vs Komputer',
      () => Navigator.pop(context, Mode.cpu),
      icon: Icons.smart_toy_outlined,
    ),
    gap,
    GameButton(
      'Satu HP',
      () => Navigator.pop(context, Mode.local),
      icon: Icons.groups_rounded,
      skin: 'tombol-sekunder',
    ),
  ]);
}
