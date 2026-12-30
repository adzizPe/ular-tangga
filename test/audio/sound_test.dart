import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ular_tangga/services/audio/sound.dart';
import 'package:ular_tangga/services/storage/settings.dart';
import 'package:ular_tangga/game/controllers/turn.dart';
import 'package:ular_tangga/game/models/match_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'musik dan efek tetap diputar pelan saat suara aktif, hening saat iklan atau jeda',
    () async {
      final played = <String>[];
      final states = <Map>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(Sound.channel, (
        MethodCall call,
      ) async {
        if (call.method == 'play') {
          played.add(call.arguments);
        }
        if (call.method == 'sync') {
          states.add(call.arguments);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(Sound.channel, null),
      );
      SharedPreferences.setMockInitialValues({});
      final s = Settings(await SharedPreferences.getInstance());
      final audio = Sound(s);
      audio
        ..sync()
        ..play('dice')
        ..foreground = false
        ..sync()
        ..play('efekpion');
      audio
        ..foreground = true
        ..ad = true
        ..sync()
        ..play('efek-menang');
      audio
        ..ad = false
        ..voice = true
        ..sync()
        ..play('efekpion');
      await s.change('effects', false);
      audio
        ..voice = false
        ..sync()
        ..play('dice');
      expect(played, ['dice', 'efekpion']);
      expect(states.map((e) => e['voice']), [false, false, false, true, false]);
      expect(states.map((e) => e['music']), [true, false, false, true, true]);
      expect(Settings(await SharedPreferences.getInstance()).effects, false);
    },
  );
  test('kontak tunggal, lima langkah termasuk mundur, kemenangan tepat', () {
    for (final light in [false, true]) {
      final bounce = TurnTimeline(Move(0, 96, 5), light);
      expect(bounce.sounds(bounce.contact - 1), isEmpty);
      expect(bounce.sounds(bounce.contact), ['dice']);
      expect(bounce.sounds(bounce.contact), isEmpty);
      expect(bounce.sounds(bounce.duration), List.filled(5, 'efekpion'));
      expect(bounce.sounds(bounce.duration), isEmpty);
      final win = TurnTimeline(Move(0, 96, 4), light);
      expect(win.sounds(win.duration - 1), [
        'dice',
        ...List.filled(4, 'efekpion'),
      ]);
      expect(win.sounds(win.duration), ['confetti-pop-sound']);
      expect(win.sounds(win.duration), isEmpty);
    }
  });
}
