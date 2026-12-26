import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ular_tangga/main.dart' as app;
import 'package:ular_tangga/widgets/player_card.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('permainan satu HP dari instalasi bersih tanpa internet', (
    t,
  ) async {
    await app.main();
    await t.pumpAndSettle();
    if (find.text('Absensi harian').evaluate().isNotEmpty) {
      await t.tap(find.byTooltip('Tutup'));
      await t.pumpAndSettle();
    }
    if (find.text('Usia pemain').evaluate().isNotEmpty) {
      await t.tap(find.text('Lewati'));
      await t.pumpAndSettle();
    }
    await t.tap(find.bySemanticsLabel('Satu HP'));
    await t.pumpAndSettle();
    await t.tap(find.text('3'));
    await t.tap(find.text('Mulai baru'));
    await t.pumpAndSettle();
    expect(find.byType(PlayerCard), findsNWidgets(3));
    await binding.watchPerformance(() async {
      await t.tap(find.text('Lempar'));
      await t.pumpAndSettle();
    }, reportKey: 'giliran_lokal');
    await t.tap(find.byTooltip('Menu Utama'));
    await t.pumpAndSettle();
    expect(find.textContaining('Lanjutkan'), findsOneWidget);
  });
}
