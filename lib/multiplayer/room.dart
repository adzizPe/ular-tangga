import '../game/models/match_state.dart';

final codePattern = RegExp(r'^(?:[A-F0-9]{10}|[0-9]{8})$');
typedef Member = ({int seat, String name, bool ready, bool connected});

class Room {
  Room(Json data)
    : kind = data['kind'] ?? 'private',
      matchId = data['matchId'],
      code = data['code'],
      seat = data['seat'],
      capacity = data['capacity'],
      host = data['hostSeat'],
      revision = data['revision'],
      status = data['status'],
      deadline = data['deadline'],
      serverTime = data['serverTime'],
      expires = data['expiresAt'],
      reason = data['reason'],
      game = MatchState.restore(data['game']),
      members = [
        for (final p in data['members'] as List)
          (
            seat: p['seat'] as int,
            name: p['name'] as String,
            ready: p['ready'] as bool,
            connected: p['connected'] as bool,
          ),
      ] {
    final seats = members.map((m) => m.seat).toSet();
    if (!codePattern.hasMatch(code) ||
        capacity < 2 ||
        capacity > 4 ||
        revision < 0 ||
        expires <= serverTime ||
        members.length != seats.length ||
        !seats.contains(seat) ||
        !seats.contains(host) ||
        members.any(
          (p) =>
              p.seat < 0 ||
              p.seat >= capacity ||
              p.name.isEmpty ||
              p.name.length > 24,
        ) ||
        !{'lobby', 'playing', 'finished', 'closed'}.contains(status) ||
        data['game'] != null &&
            (game == null || game!.positions.length != capacity) ||
        status == 'lobby' && game != null ||
        status == 'playing' &&
            (game == null ||
                game!.winner != null ||
                !seats.contains(game!.turn) ||
                deadline == null) ||
        status == 'finished' && game?.winner == null) {
      throw const FormatException('Ruang tidak valid');
    }
  }
  final String? matchId;
  final String kind, code, status, reason;
  bool get public => kind != 'private';
  final int seat, capacity, revision, serverTime, expires, host;
  final int? deadline;
  final MatchState? game;
  final List<Member> members;
  final _elapsed = Stopwatch()..start();
  int get seconds =>
      (((deadline ?? serverTime) - serverTime - _elapsed.elapsedMilliseconds) /
              1000)
          .ceil()
          .clamp(0, 60);
  Member get me => members.firstWhere((m) => m.seat == seat);
  bool get owner => host == seat;
  bool allows(String action) => switch (action) {
    'ready' => status == 'lobby',
    'start' =>
      status == 'lobby' &&
          owner &&
          members.length == capacity &&
          members.every((m) => m.ready),
    'roll' => status == 'playing' && game?.turn == seat && seconds > 0,
    'rematch' => !public && status == 'finished' && owner,
    'leave' => true,
    _ => false,
  };
}
