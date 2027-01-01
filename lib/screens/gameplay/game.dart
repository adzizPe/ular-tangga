import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../ads/ads.dart';
import '../../core/assets/art.dart';
import '../../game/board/board.dart';
import '../../game/controllers/turn.dart';
import '../../game/dice/cube.dart';
import '../../game/models/match_state.dart';
import '../../game/rules/board_map.dart';
import '../../multiplayer/session.dart';
import '../../multiplayer/social.dart';
import '../../multiplayer/arena.dart';
import '../../services/storage/settings.dart';
import '../../widgets/player_card.dart';
import '../../widgets/rimba.dart';
import '../settings/preferences.dart';
import '../settings/voice_access.dart';
import '../victory/victory.dart';

class Game extends StatefulWidget {
  const Game({
    required this.ads,
    required this.textures,
    required this.mode,
    required this.initial,
    this.online,
    this.social,
    this.die = fairDie,
    super.key,
  });
  final Ads ads;
  final Textures textures;
  final Mode mode;
  final MatchState initial;
  final Online? online;
  final Social? social;
  final int Function() die;
  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late MatchState game;
  late final AnimationController controller;
  final stage = GlobalKey(),
      board = GlobalKey(),
      origins = List.generate(4, (_) => GlobalKey());
  final cardFrames = List.generate(4, (_) => ValueNotifier<int>(0));
  final faces = List.filled(4, 1);
  final anchors = List.generate(4, (_) => LayerLink());
  final bubbles = <int, String>{};
  final timers = <int, Timer>{};
  static const turnSeconds = 30;
  int remaining = turnSeconds;
  int? attemptedDeadline;
  // Batas Marendal saat ini 60 detik sejak hasil sebelumnya disahkan.
  int serverReserve = 60 - turnSeconds;
  Timer? tick;
  TurnTimeline? line;
  bool dialogOpen = false, foreground = true, leaving = false;

  int square = -1;
  Ads get ads => widget.ads;
  Settings get settings => ads.sound.settings;
  Online? get online => widget.online;
  Social? get social => widget.social;
  bool get bot => widget.mode == Mode.cpu && game.turn != 0;
  bool get light => settings.light || MediaQuery.disableAnimationsOf(context);
  bool get busy => line != null;
  bool get running => foreground && !busy && !leaving && game.winner == null;
  bool get ready => running && !dialogOpen;
  int get self => online?.room?.seat ?? 0;
  int get active => line?.move.player ?? game.turn;
  List<int> get seats =>
      online?.room?.members.map((p) => p.seat).toList() ??
      List.generate(game.positions.length, (i) => i);
  int get _bottomCount => game.positions.length == 2 ? 1 : 2;
  // Di satu HP, pemain duduk berhadapan. Mode lain tetap relatif ke pemain sendiri.
  ({List<int> top, List<int> bottom}) get _rows {
    final players = seats;
    if (widget.mode == Mode.local) {
      return (
        top: players.sublist(_bottomCount),
        bottom: players.sublist(0, _bottomCount),
      );
    }
    if (players.length == 4) {
      int relative(int step) => (self + step) % 4;
      return (top: [relative(1), relative(2)], bottom: [self, relative(3)]);
    }
    if (players.length == 3) {
      final others = players.where((i) => i != self).toList()
        ..sort((a, b) => ((a - self) % 4).compareTo((b - self) % 4));
      return (top: [others.first], bottom: [self, others.last]);
    }
    return (top: players.where((i) => i != self).toList(), bottom: [self]);
  }

  bool _atTop(int seat) => widget.mode == Mode.local && seat >= _bottomCount;

  Widget _faceSeat(int seat, Widget child) => widget.mode == Mode.local
      ? RotatedBox(quarterTurns: _atTop(seat) ? 2 : 0, child: child)
      : child;

  int character(int i) {
    if (online != null || teams) return i;
    final chosen = settings.wallet['animal'];
    return i == 0
        ? chosen
        : i == chosen
        ? 0
        : i;
  }

  bool get teams =>
      game.variant == Variant.team || online?.room?.kind == 'team';
  bool wins(int i) => teams ? i % 2 == self % 2 : i == self;
  String name(int i) =>
      (teams ? 'Tim ${i.isEven ? 'A' : 'B'} • ' : '') + _nickname(i);
  String _nickname(int i) => switch (widget.mode) {
    Mode.cpu =>
      i == 0
          ? (settings.wallet.nickname == 'Pemain'
                ? 'Kamu'
                : settings.wallet.nickname)
          : game.positions.length == 2
          ? 'Komputer'
          : 'Komputer $i',
    Mode.local => 'Pemain ${i + 1}',
    Mode.online =>
      online?.room?.members.where((m) => m.seat == i).firstOrNull?.name ??
          'Pemain ${i + 1}',
  };
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    game = widget.initial;
    ads.sound
      ..game = true
      ..sync();
    controller = AnimationController(
      vsync: this,
      animationBehavior: AnimationBehavior.preserve,
    )..addListener(_frame);
    if (game.last != null) faces[game.last!.player] = game.last!.die;
    online?.onRoll = _receive;
    social?.react = _react;
    social?.addListener(_socialChanged);
    if (social != null) settings.addListener(_voiceAccessChanged);
    if (online != null && game.winner != null) _record(game);
    _schedule();
  }

  int? _recorded;
  void _record(MatchState state) {
    if (_recorded == state.rolls) return;
    _recorded = state.rolls;
    if (online?.room?.public == true && state.winner != null) {
      final wallet = settings.wallet;
      unawaited(
        ArenaApi.standings(
          wallet.nickname,
        ).then(wallet.syncArena).catchError((Object _) => false),
      );
    }
    final room = online?.room;
    unawaited(
      settings.wallet.record(
        state,
        self: self,
        online: room != null,
        friend: widget.mode == Mode.local || room?.public == false,
        team: teams,
        receipt:
            room?.matchId ??
            (room == null ? null : '${room.code}.${room.revision}'),
      ),
    );
  }

  @override
  void didUpdateWidget(Game oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (online != null) {
      final changed =
          widget.initial.turn != game.turn ||
          widget.initial.rolls != game.rolls;
      if (changed) {
        _cancel();
        faces.fillRange(0, 4, 1);
      }
      game = widget.initial;
      if (changed && game.rolls > 0) _record(game);
      if (changed) {
        serverReserve = 60 - turnSeconds;
        remaining = turnSeconds;
        _schedule();
      }
      if (game.last != null && !busy) faces[game.last!.player] = game.last!.die;
    }
  }

  void _socialChanged() {
    if (mounted) setState(() {});
  }

  void _receive(MatchState next) {
    if (!mounted || !foreground || dialogOpen || leaving) return;
    _cancel();
    _begin(next);
  }

  void _schedule() {
    tick?.cancel();
    if (!running || (dialogOpen && online == null)) return;
    final seat = game.turn;
    if (bot) {
      tick = Timer(
        const Duration(milliseconds: 950),
        () => _roll(seat, automatic: true),
      );
      return;
    }
    // Room privat memakai tenggat server langsung. Sesi lama menyediakan cadangan waktu.
    int secondsLeft(int local) {
      final room = online?.room;
      if (room == null) return local;
      return min(
        local,
        max(0, room.seconds - (room.code.length == 8 ? 0 : serverReserve)),
      );
    }

    remaining = secondsLeft(remaining);
    final initial = remaining;
    tick = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!running || seat != game.turn) {
        timer.cancel();
        return;
      }
      // Timer.tick juga mencakup interval yang terlewat saat layar sibuk.
      final left = secondsLeft(max(0, initial - timer.tick));
      if (remaining != left) {
        remaining = left;
        cardFrames[seat].value++;
      }
      if (remaining > 0) return;
      final session = online;
      if (session != null) {
        final deadline = session.room?.deadline;
        if (seat != self || deadline == null || deadline == attemptedDeadline) {
          timer.cancel();
          return;
        }
        if (!session.can('roll')) return;
        attemptedDeadline = deadline;
        timer.cancel();
        session.act('roll');
        return;
      }
      timer.cancel();
      _roll(seat, automatic: true);
    });
  }

  Future<void> _roll(int seat, {bool automatic = false}) async {
    if (!ready || seat != game.turn || (bot && !automatic)) return;
    if (online != null) {
      if (online!.can('roll')) online!.act('roll');
      return;
    }
    if (!automatic) ads.policy.action();
    var die = widget.die();
    int? power;
    final animal = character(seat);
    if (game.variant == Variant.twin || game.available) {
      final twin = game.variant == Variant.twin;
      final extra = twin ? widget.die() : 0;
      if (automatic) {
        if (twin) {
          if (game.roll(extra).positions[seat] >
              game.roll(die).positions[seat]) {
            die = extra;
          }
        } else if (bot && game.positions[seat] >= 15) {
          power = animal;
        }
      } else {
        tick?.cancel();
        setState(() => dialogOpen = true);
        BuildContext? prompt;
        final timeout = Timer(Duration(seconds: max(1, remaining)), () {
          final ctx = prompt;
          if (ctx != null &&
              ctx.mounted &&
              ModalRoute.of(ctx)?.isCurrent == true) {
            Navigator.pop(ctx);
          }
        });
        final chosen = await dialog<int>(
          context,
          Builder(
            builder: (ctx) {
              prompt = ctx;
              return _faceSeat(
                seat,
                Panel(twin ? 'Dadu Kembar' : 'Power Up', [
                  if (twin)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (final face in [die, extra])
                          toolButton(
                            'Pilih $face',
                            art('dice/dadu-$face', width: 70),
                            () => Navigator.pop(ctx, face),
                          ),
                      ],
                    )
                  else ...[
                    avatar(animal, 68),
                    gap,
                    Text(
                      [
                        'Lewati giliran pemain berikutnya.',
                        'Hasil awal $die. Ambil hasil kedua sebagai gantinya.',
                        'Abaikan ular pada lemparan ini.',
                        'Tukar petak dengan lawan terdepan sebelum melangkah.',
                      ][animal],
                      textAlign: TextAlign.center,
                    ),
                    gap,
                    GameButton(abilities[animal], () => Navigator.pop(ctx, 1)),
                    gap,
                    GameButton(
                      'Simpan kemampuan',
                      () => Navigator.pop(ctx, 0),
                      skin: 'tombol-sekunder',
                    ),
                  ],
                ]),
              );
            },
          ),
        );
        timeout.cancel();
        if (!mounted) return;
        dialogOpen = false;
        if (twin) {
          die = chosen ?? die;
        } else if (chosen == 1) {
          power = animal;
        }
      }
      if (power == 1) die = widget.die();
    }
    final next = game.roll(die, ability: power);
    _save(next);
    if (next.winner != null &&
        (widget.mode == Mode.local || wins(next.winner!))) {
      unawaited(
        settings.wallet.finish(cpu: widget.mode == Mode.cpu).then((ok) {
          if (mounted && !ok) notice(context, 'Progres misi belum tersimpan.');
        }),
      );
    }
    _begin(next);
  }

  void _save(MatchState state) {
    settings.save(widget.mode, state).then((ok) {
      if (!ok && mounted) notice(context, 'Progres belum dapat disimpan.');
    });
  }

  void _begin(MatchState next) {
    _record(next);
    tick?.cancel();
    remaining = turnSeconds;
    final move = next.last!;
    final timeline = TurnTimeline(move, light);
    if (next.winner != null && !light) {
      precacheImage(const AssetImage(confetti), context);
    }
    setState(() {
      game = next;
      line = timeline;
      square = move.from;
    });
    controller.duration = Duration(milliseconds: timeline.duration);
    controller.forward(from: 0);
  }

  void _frame() {
    final t = line;
    if (t == null || !mounted || !foreground) return;
    final ms = (controller.value * t.duration).round();
    for (final sound in t.sounds(ms)) {
      ads.sound.play(sound);
    }
    final current = t.position(ms);
    final face = ms >= t.flight || t.light ? t.move.die : faces[t.move.player];
    if (ms == t.duration) {
      setState(() {
        line = null;
        faces[t.move.player] = t.move.die;
      });
      if (widget.mode == Mode.cpu &&
          t.move.player != 0 &&
          game.winner == null) {
        _react(t.move.player, switch (t.move.kind) {
          'snake' => 'sedih',
          'ladder' => 'keren',
          _ => game.rolls % 4 == 0 ? 'semangat' : 'bingung',
        });
      }
      // Beri 30 detik penuh setelah animasi, termasuk pada giliran bonus.
      final room = online?.room;
      if (room != null) serverReserve = max(1, room.seconds - turnSeconds);
      _schedule();
    } else if (current != square || faces[t.move.player] != face) {
      square = current;
      faces[t.move.player] = face;
      cardFrames[t.move.player].value++;
    }
  }

  void _react(int seat, String key) {
    if (!mounted || !foreground) return;
    timers[seat]?.cancel();
    setState(() => bubbles[seat] = key);
    timers[seat] = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => bubbles.remove(seat));
    });
  }

  void _cancel() {
    tick?.cancel();
    controller.stop();
    line = null;
    if (game.last != null) faces[game.last!.player] = game.last!.die;
    for (final timer in timers.values) {
      timer.cancel();
    }
    bubbles.clear();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (!foreground) {
      _cancel();
    } else {
      _schedule();
    }
    setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (social != null) settings.removeListener(_voiceAccessChanged);
    online?.onRoll = null;
    social?.react = null;
    social?.removeListener(_socialChanged);
    _cancel();
    ads.sound
      ..game = false
      ..sync();
    for (final frame in cardFrames) {
      frame.dispose();
    }
    controller.dispose();
    super.dispose();
  }

  void _reset() {
    _cancel();
    setState(() {
      _recorded = null;
      game = MatchState.start(game.positions.length, variant: game.variant);
      remaining = turnSeconds;
      faces.fillRange(0, 4, 1);
      leaving = false;
    });
    _save(game);
    _schedule();
    ads.policy.newMatch();
    ads.preload();
  }

  void _home() {
    if (leaving || ads.policy.showing) return;
    if (online != null) {
      unawaited(_leaveGame());
      return;
    }
    _cancel();
    leaving = true;
    if (game.rolls > 0 && game.winner == null) {
      ads.policy.action();
      ads.proceed(
        localResult: true,
        next: () {
          if (mounted) Navigator.pop(context);
        },
      );
    } else {
      Navigator.pop(context);
    }
  }

  void _result(bool again) {
    if (leaving) return;
    if (online != null) {
      if (again) {
        online!.act('rematch');
      } else {
        _home();
      }
      return;
    }
    setState(() => leaving = true);
    ads.policy.action();
    ads.proceed(
      localResult: game.winner != null && !busy,
      next: () {
        if (!mounted) return;
        leaving = false;
        if (again) {
          _reset();
        } else {
          _home();
        }
      },
    );
  }

  Future<void> _settings() async {
    if (busy || dialogOpen) return;
    dialogOpen = true;
    if (online == null) tick?.cancel();
    await dialog(
      context,
      Preferences(ads, reset: online == null ? _reset : null),
    );
    if (mounted) {
      dialogOpen = false;
      setState(() {});
      if (online == null) _schedule();
    }
  }

  Future<void> _chooseEmote(int seat) async {
    final result = await dialog<String>(
      context,
      Builder(
        builder: (ctx) => _faceSeat(
          seat,
          Panel(name(seat), [
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (final e in emotes)
                  toolButton(
                    e,
                    art('emoji/emote-$e', width: 51),
                    () => Navigator.pop(ctx, e),
                  ),
              ],
            ),
          ]),
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (social != null) {
      social!.emote(result);
    } else {
      _react(seat, result);
    }
  }

  bool _requestingVoice = false;
  void _voiceAccessChanged() {
    final s = social;
    if (s == null || (!s.speaking && !s.joining)) return;
    if (!settings.allowsVoice(public: online?.room?.public ?? true)) s.leave();
  }

  Future<void> _voice() async {
    final room = online?.room;
    if (room == null || room.status != 'playing') return;
    final s = social!;
    if (s.speaking) {
      s.toggleMic();
      return;
    }
    if (_requestingVoice || s.joining || leaving) return;
    _requestingVoice = true;
    try {
      bool canJoin() =>
          mounted &&
          !leaving &&
          game.winner == null &&
          room.code == online?.room?.code &&
          room.matchId == online?.room?.matchId &&
          room.kind == online?.room?.kind &&
          online?.room?.status == 'playing' &&
          settings.allowsVoice(public: room.public);
      if (!settings.allowsVoice(public: room.public)) {
        final previous = settings.voiceAccess;
        await manageVoice(context, settings);
        if (mounted &&
            room.public &&
            previous == VoiceAccess.off &&
            settings.voiceAccess == VoiceAccess.friends) {
          notice(context, 'Obrolan hanya diaktifkan untuk Room Teman.');
        }
        if (!canJoin()) return;
      }
      final who = room.public
          ? 'Semua pemain yang ikut obrolan bisa mendengarmu, termasuk lawan yang belum kamu kenal.'
          : 'Pemain yang ikut obrolan di room ini bisa mendengarmu.';
      if (!mounted) return;
      final ok = await confirm(
        context,
        'Gabung suara?',
        '$who Jangan bagikan alamat, nomor HP, atau sandi. '
            'Keluar dari obrolan jika merasa tidak nyaman.',
        'Gabung',
      );
      if (!mounted || !ok || !foreground || !canJoin()) return;
      if (!online!.connected) {
        notice(context, 'Room belum tersambung. Coba lagi setelah terhubung.');
        return;
      }
      await s.join();
    } finally {
      _requestingVoice = false;
    }
  }

  Future<void> _leaveGame() async {
    final o = online!, room = o.room;
    if (room == null || dialogOpen || leaving) return;
    final route = ModalRoute.of(context)!;
    dialogOpen = true;
    final confirmed = await dialog<bool>(
      context,
      Builder(
        builder: (ctx) => Panel('Yakin ingin keluar?', [
          if (!room.public)
            label('Kode room  ${room.code}', style: numberStyle),
          gap,
          Text(
            room.status == 'finished'
                ? room.public
                      ? 'Kembali ke menu utama?'
                      : 'Room ini akan ditutup untuk semua pemain.'
                : 'Jika kamu keluar, permainan berhenti untuk semua pemain.',
            textAlign: TextAlign.center,
          ),
          if (!room.public && room.owner) ...[
            gap,
            const Text(
              'Room Card yang sudah dipakai tidak dikembalikan.',
              textAlign: TextAlign.center,
              style: TextStyle(color: gold),
            ),
          ],
          gap,
          GameButton('Kembali', () => Navigator.pop(ctx, false)),
          gap,
          GameButton(
            'Keluar ruang',
            () => Navigator.pop(ctx, true),
            skin: 'tombol-peringatan',
          ),
        ]),
      ),
    );
    if (!mounted) return;
    dialogOpen = false;
    if (confirmed != true || room.code != o.room?.code) return;
    if (!o.can('leave')) {
      notice(context, 'Tunggu hingga tersambung, lalu coba keluar lagi.');
      unawaited(o.refresh());
      return;
    }
    setState(() => leaving = true);
    final left = await o.act('leave');
    if (left && route.isCurrent) {
      route.navigator?.pop();
    } else if (mounted && !left) {
      setState(() => leaving = false);
      _schedule();
      notice(context, 'Gagal keluar. Periksa koneksi dan coba lagi.');
    }
  }

  Rect _bounds(GlobalKey key) {
    final item = key.currentContext?.findRenderObject(),
        root = stage.currentContext?.findRenderObject();
    if (item is! RenderBox || root is! RenderBox || !item.hasSize) {
      return Rect.zero;
    }
    return MatrixUtils.transformRect(
      item.getTransformTo(root),
      Offset.zero & item.size,
    );
  }

  Widget _player(int i, bool compact, {bool short = false}) =>
      ValueListenableBuilder<int>(
        valueListenable: cardFrames[i],
        builder: (_, value, child) => CompositedTransformTarget(
          link: anchors[i],
          child: _faceSeat(
            i,
            PlayerCard(
              character: character(i),
              tinted: i == self && settings.wallet['c'] == 1,
              seat: i,
              name: name(i) + (online != null && i == self ? ' (Kamu)' : ''),
              position: busy && i == active ? square : game.positions[i],
              face: faces[i],
              origin: origins[i],
              active: i == active,
              cpu: widget.mode == Mode.cpu && i != 0,
              compact: compact,
              short: short,
              busy: busy,
              bonus: i == active && !busy && game.bonus,
              seconds: !busy && game.winner == null && i == active && !bot
                  ? remaining
                  : null,
              emote: bubbles[i],
              onEmote: (widget.mode == Mode.local || self == i)
                  ? () => _chooseEmote(i)
                  : null,
              onRoll:
                  ready && i == active && !bot && (online?.can('roll') ?? true)
                  ? () => _roll(i)
                  : null,
            ),
          ),
        ),
      );

  Widget _board() {
    final list = seats;
    return Center(
      child: AspectRatio(
        aspectRatio: 1,
        child: Semantics(
          key: board,
          label: 'Papan Ular Tangga, ${game.limit} petak',
          child: _faceBoard(
            Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    painter: BoardPainter(widget.textures, game),
                  ),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: PawnsPainter(
                      widget.textures,
                      game,
                      list,
                      line,
                      controller,
                      settings.wallet['t'] == 1 ? self : -1,
                      List.generate(4, character),
                    ),
                  ),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: cardFrames[active],
                  builder: (_, value, child) => Align(
                    alignment: const Alignment(0, .96),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final i in list)
                          if ((i == active && busy
                                  ? square
                                  : game.positions[i]) ==
                              0)
                            avatar(character(i), 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _faceBoard(Widget child) {
    if (widget.mode != Mode.local) return child;
    // Selama dadu dan pion bergerak, active masih menunjuk pelempar.
    // Papan dan pion diputar bersama tanpa mengubah koordinat permainan.
    final top = _atTop(active);
    if (light) return RotatedBox(quarterTurns: top ? 2 : 0, child: child);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: top ? 1.0 : 0.0),
      duration: const Duration(milliseconds: 340),
      child: child,
      builder: (_, progress, board) {
        final angle = pi * .5 * (1 - cos(pi * progress));
        // Sisakan ruang untuk sudut papan selama berputar, termasuk di HP kecil.
        final edge = min(angle, min(pi - angle, pi / 4));
        final scale = 1 / (cos(edge) + sin(edge));
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.rotationZ(angle)
            ..scaleByDouble(scale, scale, 1, 1),
          child: board,
        );
      },
    );
  }

  Widget _bar({bool stacked = false}) {
    final home = toolButton(
      'Menu Utama',
      const Icon(Icons.home_rounded, size: 29),
      _home,
    );
    final settings = toolButton(
      'Pengaturan',
      art('icons/tombol-pengaturan', width: 41),
      busy ? null : _settings,
    );
    final status = _faceSeat(
      active,
      Semantics(
        liveRegion: true,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: pine.withValues(alpha: .88),
            borderRadius: BorderRadius.circular(24),
          ),
          height: 34,
          child: label(
            online != null && !online!.connected
                ? 'Menyambungkan kembali…'
                : '${game.variant != Variant.classic && !teams ? '${game.variant.label} • ' : ''}Giliran ${name(active)}',
            style: strong.copyWith(fontSize: 17),
          ),
        ),
      ),
    );
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          status,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [home, settings],
          ),
        ],
      );
    }
    return SizedBox(
      height: 50,
      child: Row(
        children: [
          home,
          Expanded(child: status),
          settings,
        ],
      ),
    );
  }

  Widget _voiceControls() {
    final s = social;
    if (s == null || online?.room?.kind == 'cup' || game.winner != null) {
      return const SizedBox.shrink();
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: const Color(0xf008332b),
        border: Border.all(
          color: s.mediaReady && !s.muted
              ? const Color(0xff95e49a)
              : const Color(0xccd6b773),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        children: [
          toolButton(
            !s.speaking
                ? 'Gabung suara'
                : s.muted
                ? 'Aktifkan mikrofon'
                : 'Bisukan mikrofon',
            s.joining
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    !s.speaking || s.muted ? Icons.mic_off : Icons.mic,
                    color: s.mediaReady && !s.muted
                        ? Colors.lightGreenAccent
                        : s.speaking && !s.muted
                        ? gold
                        : cream,
                  ),
            s.joining ? null : _voice,
          ),
          if (s.speaking) ...[
            toolButton(
              s.deafened ? 'Dengarkan pemain' : 'Bisukan pemain',
              Icon(s.deafened ? Icons.volume_off : Icons.volume_up),
              s.toggleSpeaker,
            ),
            toolButton(
              'Keluar suara',
              const Icon(Icons.call_end, color: Colors.redAccent),
              s.leave,
            ),
          ],
        ],
      ),
    );
  }

  Widget _cardRow(List<int> row, {required bool short}) {
    if (row.isEmpty) return const SizedBox.shrink();
    if (row.length == 1) return _player(row.single, false);
    return LayoutBuilder(
      builder: (_, box) {
        final compact = box.maxWidth < 570;
        Widget card(int i) =>
            Expanded(child: _player(i, compact, short: compact && short));
        return Row(
          children: [card(row.first), const SizedBox(width: 8), card(row.last)],
        );
      },
    );
  }

  Widget _fourWide(BoxConstraints box, List<int> top, List<int> bottom) {
    // Kartu di keempat sudut menjaga papan tetap sebesar tinggi layar.
    final side = ((box.maxWidth - box.maxHeight) / 2).clamp(156.0, 300.0);
    final short = box.maxHeight < 336;
    Widget pair(int column, Widget tools) => SizedBox(
      width: side,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Column(
          children: [
            if (box.maxHeight >= 310) const SizedBox(height: 32),
            _player(top[column], true, short: short),
            Expanded(child: Center(child: tools)),
            _player(bottom[column], true, short: short),
          ],
        ),
      ),
    );
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          pair(0, _bar(stacked: true)),
          SizedBox(
            width: min(box.maxHeight, box.maxWidth - 2 * side),
            child: _board(),
          ),
          pair(1, _voiceControls()),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows, winner = game.winner;
    final four = rows.top.length == 2 && rows.bottom.length == 2;
    final t = line;
    final msg = online == null
        ? ''
        : online!.error.isNotEmpty
        ? online!.error
        : social!.message.isNotEmpty
        ? social!.message
        : online!.room!.reason;
    return PopScope(
      canPop: online == null && !ads.policy.showing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (online != null) _home();
          return;
        }
        if (leaving) return;
        leaving = true;
        _cancel();
      },
      child: Jungle(
        Stack(
          key: stage,
          fit: StackFit.expand,
          children: [
            LayoutBuilder(
              builder: (_, box) {
                final wide =
                    box.maxWidth > box.maxHeight * 1.16 && box.maxWidth >= 450;
                if (four &&
                    wide &&
                    box.maxWidth >= 530 &&
                    box.maxHeight >= 272) {
                  return _fourWide(box, rows.top, rows.bottom);
                }
                final short =
                    rows.bottom.length == 2 &&
                    box.maxHeight < min(box.maxWidth, 760) + 315;
                final top = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _bar(),
                    const SizedBox(height: 6),
                    _cardRow(rows.top, short: short),
                  ],
                );
                final bottom = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 8),
                    _cardRow(rows.bottom, short: short),
                    _voiceControls(),
                    if (social?.speaking == true)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: pine,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 2,
                          ),
                          child: label(
                            social!.status,
                            style: strong.copyWith(
                              fontSize: 13,
                              color: social!.mediaReady ? cream : gold,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                  ],
                );
                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: _board()),
                      SizedBox(
                        width: min(420, max(260, box.maxWidth * .37)),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(5),
                          child: Column(children: [top, bottom]),
                        ),
                      ),
                    ],
                  );
                }
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        children: [
                          top,
                          Expanded(child: _board()),
                          bottom,
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            for (final i in seats)
              if (bubbles[i] != null)
                Positioned(
                  width: 40,
                  height: 40,
                  left: 0,
                  top: 0,
                  child: IgnorePointer(
                    child: CompositedTransformFollower(
                      link: anchors[i],
                      showWhenUnlinked: false,
                      targetAnchor: rows.top.contains(i)
                          ? Alignment.bottomCenter
                          : Alignment.topCenter,
                      followerAnchor: rows.top.contains(i)
                          ? Alignment.topCenter
                          : Alignment.bottomCenter,
                      offset: Offset(
                        0,
                        rows.top.contains(i)
                            ? (_atTop(i) && i == active && game.bonus ? 14 : 2)
                            : (i == active && game.bonus ? -14 : -2),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: i == self && settings.wallet['e'] == 1
                              ? const [
                                  BoxShadow(
                                    color: gold,
                                    blurRadius: 12,
                                    spreadRadius: 3,
                                  ),
                                ]
                              : null,
                        ),
                        child: art(
                          'emoji/emote-${bubbles[i]}',
                          height: 40,
                          label: '${name(i)}, ${bubbles[i]}',
                        ),
                      ),
                    ),
                  ),
                ),
            if (t != null)
              IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: CubePainter(
                      widget.textures,
                      t,
                      controller,
                      () => _bounds(origins[t.move.player]).center,
                      () => _bounds(board),
                      const Offset(.5, .5),
                      fromTop: _atTop(t.move.player),
                      skin: widget.textures.readyFor(settings.wallet.dice)
                          ? settings.wallet.dice
                          : 0,
                      aura: settings.wallet['g'] == 1,
                    ),
                  ),
                ),
              ),
            if (winner != null && !busy)
              _faceSeat(
                winner,
                Victory(
                  name(winner),
                  character(winner),
                  light,
                  leaving || online != null && !online!.can('rematch')
                      ? null
                      : () => _result(true),
                  leaving ? null : () => _result(false),
                  stars: wins(winner) && settings.wallet['v'] == 1,
                  public: online?.room?.public == true,
                  detail:
                      'Petak ${game.limit} • +${wins(winner) ? 60 : 20} EXP',
                  guest: online != null && !online!.room!.owner,
                ),
              ),
            if (msg.isNotEmpty)
              IgnorePointer(
                child: Align(
                  alignment: const Alignment(0, -.51),
                  child: ColoredBox(
                    color: pine,
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Text(msg, textAlign: TextAlign.center),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
