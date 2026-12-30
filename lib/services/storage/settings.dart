import 'dart:convert';
import 'wallet.dart';
import '../reminders.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../game/models/match_state.dart';

enum Mode { cpu, local, online }

class Settings extends ChangeNotifier {
  Settings(this.db) {
    if (db.containsKey('adult')) db.remove('adult');
  }
  final SharedPreferences db;
  late final wallet = Wallet(db);
  final reminders = DailyReminders();
  bool get music => db.getBool('music') ?? true;
  bool get effects => db.getBool('effects') ?? true;
  bool get light => db.getBool('light') ?? false;
  bool get roomVoice => db.getBool('roomVoice') ?? false;
  Mode get recent => db.getString('recent') == 'cpu' ? Mode.cpu : Mode.local;
  MatchState? load(Mode mode) {
    return MatchState.restore(db.getString('v1.${mode.name}'));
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
