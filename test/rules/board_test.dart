import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ular_tangga/game/models/match_state.dart';
import 'package:ular_tangga/game/rules/board_map.dart';
import 'package:ular_tangga/game/board/board.dart';
import 'package:ular_tangga/game/dice/cube.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

void main() {
  test('100 petak unik dan seluruh jangkar seni', () {
    expect({for (int n = 1; n <= 100; n++) cell(n)}, hasLength(100));
    expect(cell(1), (x: 0, y: 9));
    expect(cell(100), (x: 0, y: 0));
    expect(jumps.length, 11);
    for (final e in jumps.entries) {
      expect(jumps.containsKey(e.value), false);
      expect((LinkArt(e.key).at(0) - point(e.key)).distance, lessThan(.001));
      expect((LinkArt(e.key).at(1) - point(e.value)).distance, lessThan(.001));
      expect(MatchState([e.key - 1, 0]).roll(1).positions.first, e.value);
    }
  });
  test('semua posisi, hasil dadu, kursi, pantulan dan pemulihan', () {
    for (int count = 2; count <= 4; count++) {
      for (int i = 0; i < count; i++) {
        for (int n = 0; n < 100; n++) {
          for (int d = 1; d <= 6; d++) {
            final s = MatchState(List.filled(count, 0)..[i] = n, turn: i),
                next = s.roll(d);
            final end = n + d > 100 ? 200 - n - d : n + d;
            expect(next.positions[i], jumps[end] ?? end);
            expect(next.turn, d == 6 || end == 100 ? i : (i + 1) % count);
            expect(next.winner, end == 100 ? i : null);
            expect(s.positions[i], n);
            expect(
              MatchState.restore(jsonEncode(next))?.toJson(),
              next.toJson(),
            );
          }
        }
      }
    }
  });
  test('contoh wajib, enam beruntun, sesi rusak dan terminal', () {
    final s = MatchState([96, 0]);
    expect(s.roll(5).last!.path, [97, 98, 99, 100, 99]);
    expect(s.roll(5).positions.first, 81);
    expect(s.roll(6).positions.first, 98);
    expect(s.roll(6).bonus, true);
    expect(s.roll(4).winner, 0);
    expect(() => s.roll(4).roll(2), throwsStateError);
    expect(MatchState([94, 0]).roll(6).bonus, false);
    expect(MatchState.start(4).roll(6).roll(6).turn, 0);
    expect(() => s.roll(7), throwsRangeError);
    for (final data in [
      '{',
      null,
      {...s.toJson(), 'turn': 2},
      {...s.toJson(), 'version': 0},
      {
        ...s.toJson(),
        'positions': [100, 100],
      },
    ]) {
      expect(MatchState.restore(data), isNull);
    }
  });
  test('berbagi petak tidak menendang karakter lain', () {
    final next = MatchState([9, 11, 11, 11]).roll(2);
    expect(next.positions, [11, 11, 11, 11]);
    expect(next.turn, 1);
  });
  test('proyeksi mempertahankan hasil enam sisi', () {
    for (int i = 1; i <= 6; i++) {
      final front = rotation(i, 1) * faceRotation(i);
      expect(front.rotated3(Vector3(0, 0, 1)).z, greaterThan(.99));
      expect(lift(900 / 1900), closeTo(0, .001));
      expect(lift(.6), greaterThan(0));
      expect(lift(1), 0);
    }
  });
}
