import 'dart:convert';
import 'wallet.dart';
import '../reminders.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../game/models/match_state.dart';

enum Mode { cpu, local, online }

enum VoiceAccess { off, friends, all }

class Settings extends ChangeNotifier {
  Settings(this.db) {
    if (db.containsKey('adult')) db.remove('adult');
    if (db.containsKey('roomVoice')) db.remove('roomVoice');
  }
  final SharedPreferences db;
  late final wallet = Wallet(db);
  final reminders = DailyReminders();
  bool get music => db.getBool('music') ?? true;
  bool get effects => db.getBool('effects') ?? true;
  bool get light => db.getBool('light') ?? false;

  // Terpisah dari izin mikrofon Android dan setelan iklan. Jangan gunakan
  // flag usia atau izin room versi lama untuk mengaktifkan suara.
  static const _voiceKey = 'voice.access.v1';
  late VoiceAccess _voiceAccess = switch (db.get(_voiceKey)) {
    'friends' => VoiceAccess.friends,
    'all' => VoiceAccess.all,
    _ => VoiceAccess.off,
  };
  VoiceAccess get voiceAccess => _voiceAccess;
  bool allowsVoice({required bool public}) =>
      _voiceAccess == VoiceAccess.all ||
      (!public && _voiceAccess == VoiceAccess.friends);

  Future<bool> setVoiceAccess(VoiceAccess value) async {
    try {
      if (!await db.setString(_voiceKey, value.name)) return false;
    } catch (_) {
      return false;
    }
    _voiceAccess = value;
    notifyListeners();
    return true;
  }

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
