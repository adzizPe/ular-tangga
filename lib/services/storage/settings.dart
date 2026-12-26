import 'dart:convert';
import 'wallet.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../game/models/match_state.dart';

enum Mode { cpu, local, online }

class Settings extends ChangeNotifier {
  Settings(this.db);
  final SharedPreferences db;
  late final wallet = Wallet(db);
  bool get music => db.getBool('music') ?? true;
  bool get effects => db.getBool('effects') ?? true;
  bool get light => db.getBool('light') ?? false;
  bool? get adult => db.getBool('adult');
  Mode get recent => db.getString('recent') == 'cpu' ? Mode.cpu : Mode.local;
  MatchState? load(Mode mode) {
    final state = MatchState.restore(db.getString('v1.${mode.name}'));
    return mode == Mode.cpu && state?.positions.length != 2 ? null : state;
  }

  Future<void> change(String key, bool value) async {
    final pending = db.setBool(key, value);
    notifyListeners();
    await pending;
  }

  Future<bool> save(Mode mode, MatchState state) async {
    if (mode == Mode.online) return false;
    try {
      final saved = db.setString('v1.${mode.name}', jsonEncode(state));
      final selected = db.setString('recent', mode.name);
      return await saved && await selected;
    } catch (_) {
      return false;
    }
  }
}
