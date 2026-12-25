import 'dart:convert';
import '../rules/board_map.dart';

typedef Json = Map<String, dynamic>;

class Move {
  Move(this.player, this.from, this.die) : path = walkPath(from, die);
  final int player, from, die;
  final List<int> path;
  int get landing => path.last;
  int get to => jumps[landing] ?? landing;
  String get kind => to > landing
      ? 'ladder'
      : to < landing
      ? 'snake'
      : from + die > 100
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
  }) : positions = List.unmodifiable(squares) {
    final count = positions.length;
    if (count < 2 ||
        count > 4 ||
        turn < 0 ||
        turn >= count ||
        rolls < 0 ||
        rolls > 1000000 ||
        positions.any((p) => p < 0 || p > 100) ||
        positions.where((p) => p == 100).length != (winner == null ? 0 : 1) ||
        winner != null && (winner != turn || positions[turn] != 100)) {
      throw const FormatException('Papan tidak valid');
    }
  }
  factory MatchState.start(int count) =>
      MatchState(List.filled(RangeError.checkValueInInterval(count, 2, 4), 0));
  final List<int> positions;
  final int turn, rolls;
  final int? winner;
  final Move? last;
  bool get bonus => winner == null && last?.die == 6 && turn == last?.player;

  MatchState roll(int die) {
    if (winner != null) throw StateError('Sudah selesai');
    final move = Move(turn, positions[turn], die);
    final next = [...positions]..[turn] = move.to;
    return MatchState(
      next,
      turn: move.to == 100 || die == 6 ? turn : (turn + 1) % positions.length,
      winner: move.to == 100 ? turn : null,
      rolls: rolls + 1,
      last: move,
    );
  }

  Json toJson() => {
    'version': 1,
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
      final move = l == null ? null : Move(l['player'], l['from'], l['die']);
      final result = MatchState(
        List<int>.from(data['positions']),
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
