import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ular_tangga/game/models/match_state.dart';
import 'package:ular_tangga/services/storage/wallet.dart';

class _Draw extends Fake implements Random {
  _Draw(this.ticket);
  final int ticket;
  @override
  int nextInt(int max) {
    expect(max, 100);
    return ticket;
  }
}

void main() {
  test('Peluang untuk seluruh 100 hasil Spin sesuai ekonomi harian', () {
    final counts = <SpinReward, int>{};
    for (var i = 0; i < 100; i++) {
      final reward = SpinResult.draw(_Draw(i)).reward;
      counts[reward] = (counts[reward] ?? 0) + 1;
    }
    expect(counts, {
      SpinReward.zonk: 30,
      SpinReward.oneCoin: 34,
      SpinReward.twoCoins: 19,
      SpinReward.fiveCoins: 5,
      SpinReward.tenCoins: 1,
      SpinReward.experience: 10,
      SpinReward.card: 1,
    });
  });
  for (final (slot, expected) in const [
    (0, '1 Room Card', 0, 0, 1),
    (1, 'Zonk', 0, 0, 0),
    (16, '5 koin', 5, 0, 0),
    (21, '10 EXP', 0, 10, 0),
    (31, '2 koin', 2, 0, 0),
    (50, 'Zonk', 0, 0, 0),
    (65, '10 koin', 10, 0, 0),
    (66, '1 koin', 1, 0, 0),
  ].indexed) {
    test(
      'Petak $slot tepat untuk putaran gratis dan video, termasuk zonk',
      () async {
        SharedPreferences.setMockInitialValues({
          'wallet.v1': '{"coins":4,"cards":1,"xp":195,"d1":1,"d":1,"f1":1}',
        });
        final db = await SharedPreferences.getInstance();
        final (ticket, label, coins, xp, cards) = expected;
        for (final bonus in [false, true]) {
          final w = Wallet(db);
          final result = (await w.spin(bonus: bonus, random: _Draw(ticket)))!;
          expect(result.slot, slot);
          expect(result.reward.label, label);
          expect(await w.spin(bonus: bonus), isNull);
          final stored = Wallet(db);
          final n = bonus ? 2 : 1;
          expect(stored.freeSpin, isFalse);
          expect(stored.bonusSpin, !bonus);
          expect(stored.coins, 4 + n * coins);
          expect(stored.cards, 1 + n * cards);
          expect(stored['xp'], 195 + n * xp);
          expect(stored.level, xp > 0 ? 2 : 1);
          expect(stored.dice, 1);
          expect(stored['tempUntil'], 0);
          expect(stored.owns('f1'), isTrue);
          for (final item in ['d2', 'd3', 'e1']) {
            expect(stored.owns(item), isFalse);
          }
        }
      },
    );
  }
  test('Hadiah dadu yang sudah diperoleh tetap berlaku', () async {
    final until = DateTime.now()
        .add(const Duration(hours: 3))
        .millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'wallet.v1': '{"d3":1,"tempUntil":$until}',
    });
    final w = Wallet(await SharedPreferences.getInstance());
    await w.spin(bonus: false, random: _Draw(1));
    expect(w.dice, 2);
    expect(w.owns('d3'), isTrue);
    expect(w['tempUntil'], until);
    expect(w.coins, 0);
  });
  test('Klasik, Chaos, Blitz dan Survival punya aturan terpisah', () {
    expect(MatchState([5, 8]).roll(3).positions, [8, 8]);
    expect(MatchState([5, 8], variant: Variant.chaos).roll(3).positions, [
      8,
      3,
    ]);
    expect(MatchState([34, 0], variant: Variant.blitz).roll(2).winner, 0);
    expect(
      MatchState([34, 0], variant: Variant.blitz).roll(4).positions.first,
      21,
    );
    expect(
      MatchState([10, 0], variant: Variant.survival).roll(2).positions.first,
      8,
    );
    expect(
      MatchState(
        [27, 0],
        variant: Variant.survival,
        rolls: 8,
      ).roll(2).positions.first,
      25,
    );
  });
  test(
    'empat kemampuan, terbatas sekali per pemain, bertahan saat disimpan',
    () {
      MatchState initial() => MatchState([24, 31, 28], variant: Variant.power);
      expect(initial().roll(3, ability: 0).turn, 2);
      expect(initial().roll(3, ability: 1).used, 1);
      expect(initial().roll(3, ability: 2).positions.first, 27);
      expect(initial().roll(3, ability: 3).positions, [34, 24, 28]);
      final state = MatchState.restore(initial().roll(6, ability: 1).toJson())!;
      expect(state.available, isFalse);
      expect(() => state.roll(4, ability: 1), throwsStateError);
    },
  );
  test('simpanan bab lama diabaikan dan mode biasa tetap bisa dilanjutkan', () {
    for (final variant in Variant.values) {
      final game = MatchState.start(4, variant: variant).roll(3);
      expect(MatchState.restore(game.toJson())?.toJson(), game.toJson());
      expect(MatchState.restore({...game.toJson(), 'chapter': 1}), isNull);
    }
  });
  test(
    'Bonus lima misi otomatis sekali dan profil tahan pemuatan ulang',
    () async {
      SharedPreferences.setMockInitialValues({});
      final db = await SharedPreferences.getInstance(), w = Wallet(db);
      await w.rename('Adzan', 1);
      Future<bool> write(MatchState g, String receipt) =>
          w.record(g, self: 0, online: true, friend: true, receipt: receipt);
      final win = MatchState([94, 25]).roll(6);
      for (int i = 0; i < 5; i++) {
        expect(await write(win, 'game$i'), isTrue);
        expect(await write(win, 'game$i'), isFalse);
        await write(MatchState([0, 5]).roll(4), 'ladder$i');
      }
      expect(w.level, 2);
      expect(w.completed, 5);
      expect(w.coins, 45);
      expect(w.cards, 1);
      await w.dailyCoins(DateTime.now());
      await write(win, 'game6');
      expect(Wallet(db).cards, 1);
      expect(Wallet(db).nickname, 'Adzan');
    },
  );
  test('spin ganda dan klaim hadiah turnamen dibatasi', () async {
    SharedPreferences.setMockInitialValues({});
    final w = Wallet(await SharedPreferences.getInstance());
    expect(await w.spin(bonus: true), isNull);
    final spins = await Future.wait([
      w.spin(bonus: false),
      w.spin(bonus: false),
    ]);
    expect(spins.nonNulls.length, 1);
    expect(await w.spin(bonus: true), isNotNull);
    expect(await w.spin(bonus: true), isNull);
    final before = w.coins;
    for (int i = 0; i < 2; i++) {
      await w.syncArena({'points': 751, 'prizes': 1});
    }
    expect(w.coins, before + 100);
    expect(w.tier, 5);
    expect(w.owns('f2'), true);
  });
}
