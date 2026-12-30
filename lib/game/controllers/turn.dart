import '../models/match_state.dart';

/// Peristiwa bunyi berasal dari waktu animasi, bukan dari build widget.
class TurnTimeline {
  TurnTimeline(this.move, this.light);
  final Move move;
  final bool light;
  int get flight => light ? 850 : 1900;
  int get contact => light ? 850 : 900;
  int get step => 360;
  int get endWalk => flight + move.die * step;
  int get duration =>
      endWalk +
      (move.to == move.landing
          ? 0
          : light
          ? 120
          : 640);
  int _previous = -1;
  Iterable<String> sounds(int ms) sync* {
    final before = _previous;
    _previous = ms;
    if (before < contact && ms >= contact) yield 'dice';
    for (int i = 0; i < move.die; i++) {
      final hit = flight + i * step + 280;
      if (before < hit && ms >= hit) yield 'efekpion';
    }
    if (move.to == move.limit && before < duration && ms >= duration) {
      yield 'confetti-pop-sound';
    }
  }

  int position(int ms) {
    if (ms < flight) return move.from;
    if (ms >= duration) return move.to;
    return move.path[((ms - flight) ~/ step).clamp(0, move.die - 1)];
  }
}
