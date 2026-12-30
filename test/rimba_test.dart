import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ular_tangga/game/models/match_state.dart';
import 'package:ular_tangga/services/storage/wallet.dart';

void main() {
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
