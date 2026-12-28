import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const prices = {
  'card': 100,
  'b1': 25,
  'b2': 50,
  'b3': 100,
  'd1': 50,
  'd2': 100,
  'd3': 200,
};
const rewards = [1, 1, 2, 3, 0];

class Wallet extends ChangeNotifier {
  Wallet(this.db) {
    try {
      final saved = db.getString(_key);
      if (saved != null) {
        final values = Map<String, int>.from(jsonDecode(saved));
        if (values.values.any((x) => x < 0) ||
            (values['b'] ?? 0) > 3 ||
            (values['d'] ?? 0) > 3) {
          invalid = true;
        } else {
          _data = values;
        }
      }
    } catch (_) {
      invalid = true;
    }
  }
  final SharedPreferences db;
  static const _key = 'wallet.v1';
  Map<String, int> _data = {};
  bool invalid = false;
  int operator [](String k) => _data[k] ?? 0;
  int get coins => this['coins'];
  int get cards => this['cards'];
  int get step => this['ads'] % 5;
  bool owns(String item) => item == 'b0' || item == 'd0' || this[item] == 1;
  Future<void> _queue = Future.value();
  Future<bool> _edit(bool Function(Map<String, int>) apply) {
    final result = _queue
        .then((_) async {
          if (invalid) return false;
          final next = {..._data};
          if (!apply(next)) return false;
          if (!await db.setString(_key, jsonEncode(next))) return false;
          _data = next;
          notifyListeners();
          return true;
        })
        .catchError((Object _) => false);
    _queue = result.then((_) {});
    return result;
  }

  Future<bool> finish({required bool cpu}) => _edit((n) {
    final key = cpu ? 'wins' : 'local', goal = cpu ? 5 : 2;
    n[key] = (this[key] + 1) % goal;
    if (n[key] == 0) n['coins'] = coins + (cpu ? 5 : 3);
    return true;
  });
  Future<bool> watch(int expected) => _edit((n) {
    if (this['ads'] != expected) return false;
    n['ads'] = expected + 1;
    if (step == 4) {
      n['cards'] = cards + 1;
    } else {
      n['coins'] = coins + rewards[step];
    }
    return true;
  });
  Future<bool> use(String id) => _edit((n) {
    final card = id == 'card';
    if (card || !owns(id)) {
      final cost = prices[id];
      if (cost == null || coins < cost) return false;
      n['coins'] = coins - cost;
      if (card) {
        n['cards'] = cards + 1;
        return true;
      }
      n[id] = 1;
    }
    n[id[0]] = int.parse(id[1]);
    return true;
  });
  Future<bool> grant(String receipt, int amount) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{12,100}$').hasMatch(receipt) || amount <= 0) {
      return false;
    }
    final key = 'payment.$receipt';
    final ok = await _edit((n) {
      if (n.containsKey(key)) return false;
      n[key] = amount;
      n['coins'] = coins + amount;
      return true;
    });
    return ok || this[key] == amount;
  }

  static int _day(DateTime now) => now.year * 10000 + now.month * 100 + now.day;
  bool get claimedGift => this['giftDay'] >= _day(DateTime.now());
  Future<bool> dailyCoins(DateTime now) => _edit((n) {
    final day = _day(now);
    if (this['coinDay'] >= day) return false;
    n['coinDay'] = day;
    n['coins'] = coins + 5;
    return true;
  });
  Future<bool> claimGift({DateTime? now}) => _edit((n) {
    final day = _day(now ?? DateTime.now());
    if (this['giftDay'] >= day) return false;
    n['giftDay'] = day;
    n['cards'] = cards + 1;
    return true;
  });

  Future<bool> attendanceBonus() => _edit((n) {
    if (this['day14'] == 1) return false;
    n['day14'] = 1;
    n['cards'] = cards + 1;
    return true;
  });
  Future<bool> startRoom(String receipt) => _edit((n) {
    final key = 'room.$receipt';
    if (n.containsKey(key)) return true;
    if (cards < 1) return false;
    n.removeWhere((k, _) => k.startsWith('room.'));
    n[key] = 1;
    n['cards'] = cards - 1;
    return true;
  });

  Future<bool> ticket() => _edit((n) {
    if (cards < 1) return false;
    n['cards'] = cards - 1;
    return true;
  });
}
