import 'dart:convert';
import '../rules/board_map.dart';

typedef Json = Map<String, dynamic>;

enum Variant {
  classic('Klasik', 'Aman berbagi petak. Angka 6 memberi giliran tambahan.'),
  chaos('Chaos', 'Mendarat bersama lawan mengirimnya mundur 5 petak.'),
  blitz('Blitz', 'Papan cepat dengan 36 petak.'),
  power('Power Up', 'Pakai kemampuan karaktermu sekali per pertandingan.'),
  survival(
    'Survival',
    'Petak merah membuatmu mundur 4 petak. Bahaya baru muncul setiap 8 lemparan.',
  ),
  twin('Dadu Kembar', 'Pilih salah satu dari dua hasil dadu.'),
  team(
    'Tim 2 vs 2',
    'Biru dan kuning melawan merah dan hijau. Satu anggota finis, tim menang.',
  );

  const Variant(this.label, this.info);
  final String label, info;
}

const chapters = [
  'Hutan Tropis',
  'Kuil Kuno',
  'Gunung Berapi',
  'Kerajaan Es',
  'Laut Kraken',
  'Istana Phoenix',
  'Gerhana Abadi',
];
const adventures = [
  Variant.classic,
  Variant.twin,
  Variant.survival,
  Variant.blitz,
  Variant.chaos,
  Variant.power,
  Variant.survival,
];
const abilities = [
  'Lewati lawan',
  'Lempar ulang',
  'Perisai ular',
  'Tukar posisi',
];
Map<int, int> links(Variant mode, int chapter, int rolls) {
  if (mode == Variant.blitz) {
    return {3: 15, 8: 20, 18: 30, 14: 1, 26: 13, 34: 21};
  }
  if (chapter == 0 && mode != Variant.survival) return jumps;
  final map = {...jumps};
  if (chapter != 0) {
    map.remove(4);
    map[4 + chapter] = 24 + chapter;
    map.remove(79);
    map[78 - chapter] = 40 + chapter;
  }
  if (mode == Variant.survival) {
    for (final cell in const [
      12,
      29,
      55,
      84,
      19,
      93,
      48,
      67,
      32,
      96,
    ].take(1 + rolls ~/ 8 + (chapter == 7 ? 3 : 0))) {
      map[cell] = cell - 4;
    }
  }
  return map;
}

class Move {
  Move(
    this.player,
    this.from,
    this.die, {
    this.limit = 100,
    this.board = jumps,
    this.shield = false,
  }) : path = walkPath(from, die, limit);
  final Map<int, int> board;
  final int limit;
  final bool shield;
  final int player, from, die;
  final List<int> path;
  int get landing => path.last;
  int get to {
    final end = board[landing] ?? landing;
    return shield && end < landing ? landing : end;
  }

  String get kind => to > landing
      ? 'ladder'
      : to < landing
      ? 'snake'
      : from + die > limit
      ? 'bounce'
      : 'move';
  Json toJson() => {
    'player': player,
    'from': from,
    'die': die,
    'landing': landing,
    'to': to,
    'kind': kind,
  };
}

class MatchState {
  MatchState(
    List<int> squares, {
    this.turn = 0,
    this.winner,
    this.rolls = 0,
    this.last,
    this.variant = Variant.classic,
    this.chapter = 0,
    this.used = 0,
    this.power,
  }) : positions = List.unmodifiable(squares) {
    final count = positions.length;
    if (chapter < 0 ||
        chapter > 7 ||
        used < 0 ||
        used > 15 ||
        power != null && (power! < 0 || power! > 3) ||
        variant == Variant.team && count != 4 ||
        count < 2 ||
        count > 4 ||
        turn < 0 ||
        turn >= count ||
        rolls < 0 ||
        rolls > 1000000 ||
        positions.any((p) => p < 0 || p > limit) ||
        positions.where((p) => p == limit).length != (winner == null ? 0 : 1) ||
        winner != null && (winner != turn || positions[turn] != limit)) {
      throw const FormatException('Papan tidak valid');
    }
  }
  factory MatchState.start(
    int count, {
    Variant variant = Variant.classic,
    int chapter = 0,
  }) => MatchState(
    List.filled(RangeError.checkValueInInterval(count, 2, 4), 0),
    variant: variant,
    chapter: chapter,
  );
  final Variant variant;
  final int chapter, used;
  final int? power;
  int get limit => variant == Variant.blitz ? 36 : 100;
  int get stars => rolls <= positions.length * (limit == 36 ? 11 : 28)
      ? 3
      : rolls <= positions.length * (limit == 36 ? 17 : 42)
      ? 2
      : 1;
  bool get available => variant == Variant.power && used & (1 << turn) == 0;
  Map<int, int> get board => links(variant, chapter, rolls);
  final List<int> positions;
  final int turn, rolls;
  final int? winner;
  final Move? last;
  bool get bonus => winner == null && last?.die == 6 && turn == last?.player;

  MatchState roll(int die, {int? ability}) {
    if (winner != null) throw StateError('Sudah selesai');
    if (ability != null && (!available || ability < 0 || ability > 3)) {
      throw StateError('Kemampuan tidak tersedia');
    }
    final next = [...positions];
    if (ability == 3) {
      final other = List.generate(next.length, (i) => i)..remove(turn);
      other.sort((a, b) => next[b].compareTo(next[a]));
      final first = other.first;
      final old = next[turn];
      next[turn] = next[first];
      next[first] = old;
    }
    final move = Move(
      turn,
      next[turn],
      die,
      board: board,
      limit: limit,
      shield: ability == 2,
    );
    next[turn] = move.to;
    if (variant == Variant.chaos) {
      for (int i = 0; i < next.length; i++) {
        if (i != turn && next[i] == move.to) {
          next[i] = (move.to - 5).clamp(0, limit);
        }
      }
    }
    return MatchState(
      next,
      variant: variant,
      chapter: chapter,
      used: ability == null ? used : used | (1 << turn),
      power: ability,
      turn: move.to == limit || die == 6
          ? turn
          : (turn + (ability == 0 ? 2 : 1)) % positions.length,
      winner: move.to == limit ? turn : null,
      rolls: rolls + 1,
      last: move,
    );
  }

  Json toJson() => {
    'version': 1,
    if (variant != Variant.classic) 'variant': variant.name,
    if (chapter != 0) 'chapter': chapter,
    if (used > 0) 'used': used,
    'power': ?power,
    'positions': positions,
    'turn': turn,
    'winner': winner,
    'rolls': rolls,
    'last': last?.toJson(),
  };
  static MatchState? restore(Object? raw) {
    try {
      final data = (raw is String ? jsonDecode(raw) : raw) as Json;
      if (data['version'] != 1 || !data.containsKey('winner')) return null;
      final l = data['last'] as Json?;
      final variant = Variant.values.byName(data['variant'] ?? 'classic');
      final int chapter = data['chapter'] ?? 0;
      final move = l == null
          ? null
          : Move(
              l['player'],
              l['from'],
              l['die'],
              limit: variant == Variant.blitz ? 36 : 100,
              board: links(variant, chapter, data['rolls'] - 1),
              shield: data['power'] == 2,
            );
      final result = MatchState(
        List<int>.from(data['positions']),
        variant: variant,
        chapter: chapter,
        used: data['used'] ?? 0,
        power: data['power'],
        turn: data['turn'],
        winner: data['winner'],
        rolls: data['rolls'],
        last: move,
      );
      if ((result.rolls == 0) != (move == null)) return null;
      if (move != null &&
          (result.positions[move.player] != move.to ||
              move.toJson().entries.any((e) => l![e.key] != e.value))) {
        return null;
      }
      return result;
    } catch (_) {
      return null;
    }
  }
}
