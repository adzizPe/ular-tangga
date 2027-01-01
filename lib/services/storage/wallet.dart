import 'dart:convert';
import 'dart:math';
import '../../game/models/match_state.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const missions = [
  ('Main 3 kali', 3, 10),
  ('Naik 3 tangga', 3, 5),
  ('Dapat angka 6', 5, 5),
  ('Menang online', 1, 15),
  ('Main dengan teman', 1, 10),
];
const ranks = [
  'Pemula Rimba',
  'Penjelajah',
  'Pemburu',
  'Penguasa Rimba',
  'Legenda Rimba',
  'Raja Rimba',
];
const metals = ['Bronze', 'Silver', 'Gold', 'Platinum', 'Diamond', 'Mythic'];
const cosmetics = {
  'f1': ('Bingkai Aurora', 'Rare', 40),
  'f2': ('Mahkota Juara', 'Mythic', 0),
  't1': ('Jejak kunang-kunang', 'Epic', 70),
  'g1': ('Aura dadu surya', 'Rare', 35),
  'v1': ('Pesta bintang', 'Legendary', 125),
  'e1': ('Emote berkilau', 'Epic', 50),
  'c1': ('Nama pirus', 'Common', 20),
  'j1': ('Gelar Penjaga Kuil', 'Epic', 80),
};

enum SpinReward {
  zonk(),
  oneCoin(coins: 1),
  twoCoins(coins: 2),
  fiveCoins(coins: 5),
  tenCoins(coins: 10),
  experience(xp: 10),
  card(cards: 1);

  const SpinReward({this.coins = 0, this.xp = 0, this.cards = 0});
  final int coins, xp, cards;

  String get label => switch (this) {
    zonk => 'Zonk',
    experience => '$xp EXP',
    card => '$cards Room Card',
    _ => '$coins koin',
  };
}

// Urutan searah jarum jam. Putaran gratis dan video memakai tabel yang sama.
const spinSlots = [
  (reward: SpinReward.card, weight: 1),
  (reward: SpinReward.zonk, weight: 15),
  (reward: SpinReward.fiveCoins, weight: 5),
  (reward: SpinReward.experience, weight: 10),
  (reward: SpinReward.twoCoins, weight: 19),
  (reward: SpinReward.zonk, weight: 15),
  (reward: SpinReward.tenCoins, weight: 1),
  (reward: SpinReward.oneCoin, weight: 34),
];

class SpinResult {
  const SpinResult(this.slot);
  final int slot;
  SpinReward get reward => spinSlots[slot].reward;

  static SpinResult draw(Random rng) {
    final total = spinSlots.fold<int>(0, (sum, s) => sum + s.weight);
    var ticket = rng.nextInt(total);
    for (final (i, sector) in spinSlots.indexed) {
      ticket -= sector.weight;
      if (ticket < 0) return SpinResult(i);
    }
    throw StateError('Bobot putaran tidak valid.');
  }
}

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
            (values['d'] ?? 0) > 3 ||
            (values['animal'] ?? 0) > 3) {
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
  bool owns(String item) =>
      item == 'd0' ||
      item == 'b0' ||
      (item.length == 2 &&
          cosmetics.containsKey('${item[0]}1') &&
          item[1] == '0') ||
      this[item] == 1;
  int get dice =>
      this['tempUntil'] > DateTime.now().millisecondsSinceEpoch ? 2 : this['d'];
  int get level => 1 + this['xp'] ~/ 200;
  int get tier => (this['points'] ~/ 150).clamp(0, 5);
  String get nickname => db.getString('profile.name') ?? 'Pemain';
  String get title => this['j'] == 1 ? 'Penjaga Kuil' : ranks[tier];
  Future<bool> rename(String name, int animal) async {
    if (!RegExp(r'^[a-zA-Z0-9 _.-]{1,18}$').hasMatch(name.trim()) ||
        animal < 0 ||
        animal > 3) {
      return false;
    }
    if (!await db.setString('profile.name', name.trim())) return false;
    return _edit((n) {
      n['animal'] = animal;
      return true;
    });
  }

  Future<bool> syncArena(Json data) => _edit((n) {
    n['points'] = data['points'];
    final prizes = data['prizes'] as int;
    if (prizes > this['champion']) {
      n['coins'] = coins + (prizes - this['champion']) * 100;
      n['f2'] = 1;
      n['champion'] = prizes;
    }
    return true;
  });
  int get today => _day(DateTime.now());
  int progress(int i) => this['missionDay'] == today ? this['task$i'] : 0;
  int get completed => [
    for (int i = 0; i < missions.length; i++)
      if (progress(i) >= missions[i].$2) i,
  ].length;

  // Progres misi berulang kembali ke nol saat hadiah masuk. Simpan jumlah
  // bonusnya terpisah agar penanda tetap terlihat sampai pemain membuka Misi.
  int get newBonusCoins => this['bonusDay'] == today ? this['bonusCoins'] : 0;
  bool get newMissions =>
      !invalid &&
      (newBonusCoins > 0 ||
          completed > (this['seenDay'] == today ? this['seenTasks'] : 0));
  Future<bool> readMissions() => _edit((n) {
    if (!newMissions) return false;
    n['seenDay'] = today;
    n['seenTasks'] = completed;
    n['bonusCoins'] = 0;
    return true;
  });
  // Pertahankan penanda klaim versi sebelumnya agar bonus tidak masuk dua kali.
  bool _dailyBonus(Map<String, int> n, int day) {
    if (n['missionDay'] != day || (n['chest'] ?? 0) >= day) return false;
    for (final (i, task) in missions.indexed) {
      if ((n['task$i'] ?? 0) < task.$2) return false;
    }
    n['cards'] = (n['cards'] ?? 0) + 1;
    n['chest'] = day;
    return true;
  }

  bool get freeSpin => this['spin'] < today;
  bool get bonusSpin => this['adSpin'] < today;

  Future<SpinResult?> spin({required bool bonus, Random? random}) async {
    late SpinResult result;
    final ok = await _edit((n) {
      if (bonus ? freeSpin || !bonusSpin : !freeSpin) return false;
      result = SpinResult.draw(random ?? Random.secure());
      final reward = result.reward;
      n[bonus ? 'adSpin' : 'spin'] = today;
      if (reward.cards > 0) n['cards'] = cards + reward.cards;
      if (reward.coins > 0) n['coins'] = coins + reward.coins;
      if (reward.xp > 0) n['xp'] = this['xp'] + reward.xp;
      return true;
    });
    return ok ? result : null;
  }

  Future<bool> record(
    MatchState game, {
    required int self,
    required bool online,
    required bool friend,
    bool team = false,
    String? receipt,
  }) => _edit((n) {
    if (game.winner == null &&
        (game.last?.player != self ||
            (game.last?.kind != 'ladder' && game.last?.die != 6))) {
      return false;
    }
    if (receipt != null) {
      final key = 'played.$receipt';
      if (this[key] >= game.rolls) return false;
      if (this[key] == 0) {
        final old = n.keys.where((k) => k.startsWith('played.')).toList();
        if (old.length >= 24) n.remove(old.first);
      }
      n[key] = game.rolls;
    }
    final day = today;
    if (this['missionDay'] > day) return false;
    if (this['missionDay'] != day) {
      n['missionDay'] = day;
      for (int i = 0; i < missions.length; i++) {
        n['task$i'] = 0;
      }
    }
    void advance(int i) {
      final key = 'task$i', goal = missions[i].$2;
      if (n[key] == goal) return;
      n[key] = (n[key] ?? 0) + 1;
      if (n[key] == goal) n['coins'] = (n['coins'] ?? 0) + missions[i].$3;
    }

    if (game.last?.player == self) {
      if (game.last?.kind == 'ladder') {
        advance(1);
        n['climbs'] = this['climbs'] + 1;
      }
      if (game.last?.die == 6) {
        advance(2);
        n['sixes'] = this['sixes'] + 1;
      }
    }
    final winner = game.winner;
    if (winner != null) {
      final won = team ? winner % 2 == self % 2 : winner == self;
      advance(0);
      if (friend) advance(4);
      if (online && won) advance(3);
      n['played'] = this['played'] + 1;
      n['victories'] = this['victories'] + (won ? 1 : 0);
      n['xp'] = this['xp'] + (won ? 60 : 20);
      n['streak'] = won ? this['streak'] + 1 : 0;
      n['best'] = max(this['best'], n['streak']!);
    }
    _dailyBonus(n, day);
    return true;
  });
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
    if (n[key] == 0) {
      final amount = cpu ? 5 : 3;
      n['bonusDay'] = today;
      n['bonusCoins'] = newBonusCoins + amount;
      n['coins'] = coins + amount;
    }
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
      final cost = prices[id] ?? cosmetics[id]?.$3;
      if (cost == 0) return false;
      if (cost == null || coins < cost) return false;
      n['coins'] = coins - cost;
      if (card) {
        n['cards'] = cards + 1;
        return true;
      }
      n[id] = 1;
    }
    if (id.startsWith('d')) n['tempUntil'] = 0;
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
    final migrated = _dailyBonus(n, day);
    if (this['coinDay'] >= day) return migrated;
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
