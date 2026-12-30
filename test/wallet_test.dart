import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ular_tangga/services/storage/wallet.dart';

void main() {
  test(
    'Tanda misi berulang tersimpan sampai dibaca tanpa menambah saldo lagi',
    () async {
      SharedPreferences.setMockInitialValues({});
      final db = await SharedPreferences.getInstance();
      final w = Wallet(db);
      await w.finish(cpu: false);
      expect(w.newMissions, isFalse);
      await w.finish(cpu: false);
      expect(Wallet(db).newMissions, isTrue);
      for (var i = 0; i < 5; i++) {
        await w.finish(cpu: true);
      }
      expect(w.newBonusCoins, 8);
      expect(await w.readMissions(), isTrue);
      expect(await w.readMissions(), isFalse);
      expect(Wallet(db).newMissions, isFalse);
      expect(w.coins, 8);
    },
  );
  test('Bonus misi kemarin tidak menyalakan tanda hari ini', () async {
    SharedPreferences.setMockInitialValues({
      'wallet.v1':
          '{"bonusDay":20200101,"bonusCoins":5,"missionDay":20200101,"task4":1}',
    });
    expect(Wallet(await SharedPreferences.getInstance()).newMissions, isFalse);
  });
  test('Tagihan hanya sekali saat dapat duplikat start dan restore', () async {
    SharedPreferences.setMockInitialValues({});
    final db = await SharedPreferences.getInstance();
    final w = Wallet(db);
    await w.claimGift();
    await w.attendanceBonus();
    await Future.wait([w.startRoom('a'), w.startRoom('a')]);
    final saved = Wallet(db);
    expect(await saved.startRoom('a'), true);
    expect(saved.cards, 1);
    expect(await saved.startRoom('b'), true);
    expect(saved.cards, 0);
  });
  test(
    'Bonus harian berbeda tanggal, tidak ganda setelah restart atau jam mundur',
    () async {
      SharedPreferences.setMockInitialValues({'wallet.v1': '{"welcome":1}'});
      final db = await SharedPreferences.getInstance();
      final w = Wallet(db);
      final today = DateTime(2026, 12, 31);
      final tomorrow = DateTime(2027, 1, 1);
      await Future.wait([
        w.dailyCoins(today),
        w.dailyCoins(today),
        w.claimGift(now: today),
      ]);
      expect(w.coins, 5);
      final next = Wallet(db);
      expect(await next.dailyCoins(tomorrow), true);
      expect(await next.claimGift(now: tomorrow), true);
      expect(await next.dailyCoins(today), false);
      expect(await next.claimGift(now: today), false);
      expect(next.coins, 10);
      expect(next.cards, 2);
    },
  );
  test(
    'Hadiah sekali meski diketuk bersamaan, dipakai dan dibuka ulang',
    () async {
      SharedPreferences.setMockInitialValues({});
      final db = await SharedPreferences.getInstance();
      final w = Wallet(db);
      expect(await Future.wait([w.claimGift(), w.claimGift()]), [true, false]);
      expect(w.cards, 1);
      expect(await w.ticket(), true);
      await db.reload();
      final again = Wallet(db);
      expect(await again.claimGift(), false);
      expect(again.cards, 0);
      expect(await again.attendanceBonus(), true);
      expect(again.cards, 1);
    },
  );
  test('Misi berulang, duplikasi reward, pembelian dan penyimpanan', () async {
    SharedPreferences.setMockInitialValues({});
    final db = await SharedPreferences.getInstance();
    final w = Wallet(db);
    expect(await w.ticket(), false);
    expect(await w.use('card'), false);
    await Future.wait([
      for (int i = 0; i < 5; i++) w.finish(cpu: true),
      for (int i = 0; i < 2; i++) w.finish(cpu: false),
    ]);
    expect(w.coins, 8);
    await Future.wait([w.watch(0), w.watch(0)]);
    expect(w.coins, 9);
    for (int i = 1; i < 5; i++) {
      expect(await w.watch(i), true);
    }
    expect(w.step, 0);
    expect(w.coins, 15);
    expect(w.cards, 1);
    expect(await w.ticket(), true);
    expect(await w.ticket(), false);
    for (int i = 0; i < 10; i++) {
      await w.finish(cpu: true);
    }
    expect(await w.use('b1'), true);
    expect(w.coins, 0);
    expect(await w.use('b0'), true);
    expect(await w.use('b1'), true);
    final saved = Wallet(db);
    expect(saved['b'], 1);
    expect(saved.owns('b1'), true);
    expect(saved.coins, 0);
    expect(await saved.grant('receipt_12345', 100), true);
    expect(await saved.grant('receipt_12345', 100), true);
    expect(saved.coins, 100);
    expect(await saved.use('card'), true);
    expect(saved.cards, 1);
    expect(await saved.attendanceBonus(), true);
    expect(await saved.attendanceBonus(), false);
    expect(saved.cards, 2);
    expect(await saved.grant('receipt_12345', 500), false);
    expect(saved.coins, 0);
  });
}
