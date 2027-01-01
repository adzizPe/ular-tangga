import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../ads/ads.dart';
import '../../core/assets/art.dart';
import '../../game/models/match_state.dart';
import '../../services/storage/settings.dart';
import '../../services/storage/attendance.dart';
import 'attendance_panel.dart';
import 'shop.dart';
import 'rimba_art.dart';
import 'journey.dart';
import 'collection.dart';
import 'rewards.dart';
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
  Timer? _midnight;

  void _syncRewards() => unawaited(s.reminders.syncRewards(s.wallet));

  void _nextDay() {
    _midnight?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(tomorrow.difference(now), () {
      if (!mounted || !ads.foreground) return;
      _nextDay();
      setState(() {});
      _visit();
    });
  }

  @override
  void initState() {
    super.initState();
    ads.menu = true;
    s.wallet.addListener(_syncRewards);
    _nextDay();
    lifecycle = AppLifecycleListener(
      onResume: () {
        _nextDay();
        unawaited(s.reminders.refresh());
        _visit();
      },
      onPause: () => _midnight?.cancel(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _visit();
      // Persiapkan papan setelah menu interaktif. Coba lagi saat dipilih.
      if (!widget.textures.ready) {
        unawaited(
          widget.textures.load(s.wallet.dice).catchError((Object _) {}),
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
    _midnight?.cancel();
    s.wallet.removeListener(_syncRewards);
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
      _syncRewards();
      await s.reminders.start();
      if (!mounted || busy || !ads.foreground) return;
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

  Future<void> _mode(Mode mode, {bool resume = false, bool cup = false}) async {
    try {
      final skin = s.wallet.dice;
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
              Builder(builder: (_) => Lobby(ads, widget.textures, cup: cup)),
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
      var variant = saved != null && saved.winner == null
          ? saved.variant
          : Variant.classic;
      state = await dialog<MatchState>(
        context,
        StatefulBuilder(
          builder: (ctx, refresh) => Panel(
            mode == Mode.cpu ? 'Vs Komputer' : 'Satu HP',
            [
              playerCount(
                count,
                (n) => refresh(() {
                  count = n;
                  if (n != 4 && variant == Variant.team) {
                    variant = Variant.classic;
                  }
                }),
              ),
              gap,

              _ModePicker(
                variant,
                (v) => refresh(() {
                  variant = v;
                  if (v == Variant.team) count = 4;
                }),
              ),
              if (mode == Mode.cpu) ...[
                gap,
                Text(
                  'Kamu melawan ${count - 1} komputer',
                  textAlign: TextAlign.center,
                ),
              ] else if (mode == Mode.local) ...[
                gap,
                const Text(
                  'Duduk berhadapan. Papan akan menghadap pemain yang mendapat giliran.',
                  textAlign: TextAlign.center,
                ),
              ],
              if (saved != null && saved.rolls > 0 && saved.winner == null) ...[
                gap,
                GameButton(
                  'Lanjutkan • ${saved.variant.label} • ${saved.positions.length}P',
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
                  if (ctx.mounted) {
                    Navigator.pop(
                      ctx,
                      MatchState.start(count, variant: variant),
                    );
                  }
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
                ? 'Video tersedia di Misi dan Spin. Tayangan dihitung oleh SDK Google.'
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

  void _panel(Widget panel) => _open(() => dialog(context, panel));
  Widget _head() {
    final w = s.wallet;
    Widget currency(Widget icon, int count) => Expanded(
      flex: 23,
      child: touch(
        'Toko • $count',
        () => _panel(Shop(ads, false)),
        trim(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            child: Row(
              children: [
                icon,
                const SizedBox(width: 4),
                Expanded(
                  child: label(
                    '$count',
                    style: numberStyle.copyWith(fontSize: 18),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        Expanded(
          flex: 53,
          child: touch(
            'Profil Pemain',
            () => _panel(ProfilePanel(w)),
            trim(
              Row(
                children: [
                  Flexible(flex: 3, child: FittedBox(child: portrait(w, 54))),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 6,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 9),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: label(
                              w.nickname,
                              style: titleStyle.copyWith(
                                fontSize: 19,
                                color: w['c'] == 1 ? sea : cream,
                              ),
                            ),
                          ),
                          Flexible(
                            child: Row(
                              children: [
                                Flexible(
                                  child: label(
                                    'Lv. ${w.level}',
                                    style: strong.copyWith(fontSize: 13),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Expanded(child: gauge(w['xp'] % 200 / 200)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              radius: 21,
            ),
          ),
        ),
        const SizedBox(width: 5),
        currency(
          const Icon(Icons.monetization_on_rounded, color: gold, size: 23),
          w.coins,
        ),
        const SizedBox(width: 4),
        currency(art('store/card', width: 24), w.cards),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Jungle(
    ListenableBuilder(
      listenable: Listenable.merge([ads, s, s.wallet]),
      builder: (context, _) {
        final w = s.wallet, saved = s.load(s.recent);
        final resume = saved != null && saved.winner == null && saved.rolls > 0;
        return LayoutBuilder(
          builder: (context, c) {
            final width = c.maxWidth;
            final wide = width > c.maxHeight * 1.15;
            final hero = Column(
              children: [
                Expanded(
                  flex: 26,
                  child: GestureDetector(
                    key: const ValueKey('ad-status'),
                    behavior: HitTestBehavior.opaque,
                    onLongPress: _status,
                    child: Center(
                      child: Semantics(
                        label: 'Ular Tangga',
                        image: true,
                        child: ShaderMask(
                          shaderCallback: (r) => const LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.white,
                              Colors.white,
                              Colors.transparent,
                            ],
                            stops: [0, .065, .935, 1],
                          ).createShader(r),
                          blendMode: BlendMode.dstIn,
                          child: ShaderMask(
                            shaderCallback: (r) => const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.white,
                                Colors.white,
                                Colors.transparent,
                              ],
                              stops: [0, .14, .86, 1],
                            ).createShader(r),
                            blendMode: BlendMode.dstIn,
                            child: sprite('menu', 30, 145, 792, 242),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 74,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 20,
                        child: Column(
                          children: [
                            Expanded(
                              child: Tooltip(
                                message: 'Absensi harian',
                                child: medallion(
                                  'Absen',
                                  29,
                                  443,
                                  () => _visit(tapped: true),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: upcoming(
                                'Rank',
                                medal: medallion('Rank', 29, 636, null),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 60,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            art('mainmenu/ilustrasi-menu'),
                            if (!s.light &&
                                !MediaQuery.disableAnimationsOf(context) &&
                                !busy)
                              const Glints(),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 20,
                        child: Column(
                          children: [
                            Expanded(
                              child: medallion(
                                'Spin',
                                688,
                                443,
                                () => _panel(DailySpin(ads)),
                                badge: w.freeSpin && !w.invalid
                                    ? 'Putaran gratis tersedia'
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: medallion(
                                'Misi',
                                688,
                                636,
                                () => _open(() async {
                                  await dialog(context, DailyTasks(ads));
                                  if (w.newMissions) await w.readMissions();
                                }),
                                badge: w.newMissions
                                    ? 'Ada misi yang baru selesai'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
            Widget carved(
              String title,
              Mode mode,
              double x,
              double y,
              double w,
              double h,
            ) => touch(
              title,
              () => _open(() => _mode(mode)),
              Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(60),
                    child: sprite('menu', x, y, w, h),
                  ),
                ],
              ),
            );
            Widget entry(String title, Mode mode) => Expanded(
              child: carved(
                title,
                mode,
                mode == Mode.cpu ? 22 : 433,
                1211,
                398,
                136,
              ),
            );
            final choices = Column(
              children: [
                if (resume)
                  Expanded(
                    flex: 15,
                    child: jewel(
                      'Lanjutkan • ${s.recent == Mode.cpu ? 'Komputer' : 'Satu HP'}',
                      Icons.play_arrow,
                      () => _open(() => _mode(s.recent, resume: true)),
                      font: 17,
                    ),
                  ),
                const SizedBox(height: 4),
                Expanded(
                  flex: 31,
                  child: carved('Main Online', Mode.online, 30, 935, 792, 258),
                ),
                const SizedBox(height: 6),
                Expanded(
                  flex: 19,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      entry('Vs Komputer', Mode.cpu),
                      const SizedBox(width: 6),
                      entry('Satu HP', Mode.local),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(flex: 14, child: upcoming('Turnamen')),
                const SizedBox(height: 9),
                Expanded(
                  flex: 27,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final (text, x, action)
                          in <(String, int, VoidCallback)>[
                            ('Koleksi', 56, () => _panel(Inventory(w))),
                            ('Toko', 258, () => _panel(Shop(ads, false))),
                            (
                              'Pengaturan',
                              458,
                              () => _panel(Preferences(ads, inMenu: true)),
                            ),
                            (
                              'Bantuan',
                              657,
                              () => _open(() => help(context, ads: ads)),
                            ),
                          ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: medallion(
                              text,
                              x,
                              1584,
                              action,
                              badge:
                                  text == 'Pengaturan' &&
                                      !w.claimedGift &&
                                      !w.invalid
                                  ? 'Room Card gratis tersedia'
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
            return Column(
              children: [
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: wide ? 920 : 520),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Column(
                          children: [
                            SizedBox(
                              height: min(60, max(38, c.maxHeight * .082)),
                              child: _head(),
                            ),
                            const SizedBox(height: 4),
                            Expanded(
                              child: wide
                                  ? Row(
                                      children: [
                                        Expanded(child: hero),
                                        Expanded(child: choices),
                                      ],
                                    )
                                  : Column(
                                      children: [
                                        Expanded(
                                          flex: resume ? 42 : 48,
                                          child: hero,
                                        ),
                                        Expanded(
                                          flex: resume ? 58 : 52,
                                          child: choices,
                                        ),
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (width >= 320 &&
                    c.maxHeight >= 430 &&
                    ads.config.banner.isNotEmpty)
                  SizedBox(
                    height: 104,
                    child: ads.allowMenu
                        ? MenuBanner(
                            ads,
                            width.floor(),
                            key: ValueKey(width.floor()),
                          )
                        : null,
                  ),
              ],
            );
          },
        );
      },
    ),
  );
}

class _ModePicker extends StatelessWidget {
  const _ModePicker(this.value, this.choose);
  final Variant value;
  final ValueChanged<Variant> choose;
  void step(int delta) =>
      choose(Variant.values[(value.index + delta) % Variant.values.length]);

  @override
  Widget build(BuildContext context) {
    final icon = switch (value) {
      Variant.classic => Icons.casino_rounded,
      Variant.chaos => Icons.cyclone,
      Variant.blitz => Icons.bolt_rounded,
      Variant.power => Icons.auto_awesome,
      Variant.survival => Icons.local_fire_department_rounded,
      Variant.twin => Icons.filter_2_rounded,
      Variant.team => Icons.groups_rounded,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (e) {
        final speed = e.primaryVelocity ?? 0;
        if (speed.abs() > 80) step(speed < 0 ? 1 : -1);
      },
      child: trim(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            children: [
              Text('Mode:', style: strong.copyWith(color: gold, fontSize: 14)),
              Row(
                children: [
                  for (final direction in [-1, 1]) ...[
                    if (direction == 1)
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(icon, size: 23, color: gold),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: label(
                                      value.label,
                                      style: titleStyle.copyWith(fontSize: 23),
                                    ),
                                  ),
                                ],
                              ),
                              if (value == Variant.classic)
                                Text(
                                  '(mode biasa)',
                                  style: strong.copyWith(
                                    fontSize: 14,
                                    color: gold,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    toolButton(
                      direction < 0 ? 'Mode sebelumnya' : 'Mode berikutnya',
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: pine,
                          border: Border.all(color: gold),
                        ),
                        child: Icon(
                          direction < 0
                              ? Icons.chevron_left_rounded
                              : Icons.chevron_right_rounded,
                          color: gold,
                          size: 30,
                        ),
                      ),
                      () => step(direction),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final v in Variant.values)
                    Container(
                      width: v == value ? 18 : 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: v == value ? gold : Colors.white38,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 2),
                child: Text(
                  value.info,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, height: 1.35),
                ),
              ),
            ],
          ),
        ),
        radius: 18,
        outline: 1.5,
        tint: const Color(0xff0d483d),
      ),
    );
  }
}
