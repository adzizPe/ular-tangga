import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';
import '../game/models/match_state.dart';
import 'api.dart';
import 'room.dart';

abstract interface class Vault {
  Future<String?> read();
  Future<void> write(String? value);
}

class RoomVault implements Vault {
  static const _storage = FlutterSecureStorage();
  static const _key = 'snakes.session.v1';
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String? value) => value == null
      ? _storage.delete(key: _key)
      : _storage.write(key: _key, value: value);
}

class Online extends ChangeNotifier {
  Online(this.api, this.vault, {this.automatic = true});
  final Api api;
  final Vault vault;
  final bool automatic;
  Room? room;
  bool connected = false, pending = false, active = true;
  bool _reading = false;
  int _epoch = 0, _sequence = 0;
  String error = '', _token = '', _code = '';
  Timer? _poll;
  void Function(MatchState game)? onRoll;
  bool get saved => _code.isNotEmpty;
  bool can(String action) =>
      active && connected && !pending && room?.allows(action) == true;
  void _schedule() {
    _poll?.cancel();
    if (active && automatic && saved && room?.status != 'closed') {
      _poll = Timer(Duration(milliseconds: connected ? 1500 : 4000), refresh);
    }
  }

  Future<void> restore() async {
    if (pending) return;
    final gen = _epoch;
    pending = true;
    notifyListeners();
    try {
      final raw = await vault.read();
      if (raw == null || gen != _epoch) return;
      final data = jsonDecode(raw);
      if (data['origin'] != _origin ||
          !codePattern.hasMatch(data['code']) ||
          !RegExp(r'^[a-f0-9]{48}$').hasMatch(data['token'])) {
        return;
      }
      _code = data['code'];
      _token = data['token'];
    } catch (_) {
      error = 'Sesi tersimpan tidak dapat dibaca.';
    } finally {
      if (gen == _epoch) {
        pending = false;
        notifyListeners();
      }
    }
    if (active) await refresh();
  }

  String get _origin => api is HttpsApi ? (api as HttpsApi).origin : 'fixture';
  void _accept(Json data, {required bool animate}) {
    final next = Room(data), old = room;
    if (saved && next.code != _code ||
        old != null &&
            (next.seat != old.seat ||
                next.revision < old.revision ||
                next.revision == old.revision &&
                    next.serverTime < old.serverTime)) {
      return;
    }
    _code = next.code;
    room = next;
    connected = true;
    error = '';
    final game = next.game, prev = old?.game;
    if (animate &&
        old?.status == 'playing' &&
        prev != null &&
        game != null &&
        next.revision == old!.revision + 1 &&
        game.rolls == prev.rolls + 1 &&
        game.last?.player == prev.turn &&
        game.last?.from == prev.positions[prev.turn]) {
      onRoll?.call(game);
    }
  }

  void _fail(Object e) {
    error = e is ApiError ? e.message : 'Sesi tidak dapat diproses.';
    connected = false;
  }

  Future<void> enter(
    String operation,
    String name,
    int capacity, {
    String code = '',
    String? password,
    Future<bool> Function()? redeem,
  }) async {
    if (!active || pending || saved) return;
    if (password != null &&
        (!RegExp(r'^[0-9]{1,4}$').hasMatch(password) ||
            redeem == null ||
            operation == 'join' && !RegExp(r'^[0-9]{8}$').hasMatch(code))) {
      error = 'Periksa kode room dan sandi 1–4 digit.';
      notifyListeners();
      return;
    }
    if (name.trim().isEmpty ||
        name.length > 24 ||
        capacity < 2 ||
        capacity > 4 ||
        operation == 'join' && !codePattern.hasMatch(code)) {
      error = const ApiError(400).message;
      notifyListeners();
      return;
    }
    final gen = _epoch;
    pending = true;
    error = '';
    notifyListeners();
    try {
      final rand = Random.secure();
      if (_token.isEmpty) {
        _token = List.generate(
          24,
          (_) => rand.nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();
      }
      final path = switch (operation) {
        'join' => 'rooms/$code/join',
        'match' => 'match',
        _ => 'rooms',
      };
      final data = await reliable(api, path, _token, {
        'password': ?password,
        'name': name.trim(),
        'capacity': capacity,
        'token': _token,
      });
      if (gen != _epoch) return;
      if (operation == 'join' && code != data['code']) {
        throw const ApiError(422);
      }
      if (password != null) {
        final snapshot = Room(data);
        if (!RegExp(r'^[0-9]{8}$').hasMatch(snapshot.code) ||
            snapshot.status != 'lobby') {
          throw const ApiError(422);
        }
        if (!await redeem!()) {
          throw const ApiError(402);
        }
        if (gen != _epoch) return;
      }
      _accept(data, animate: false);
      try {
        await vault.write(
          jsonEncode({'code': _code, 'token': _token, 'origin': _origin}),
        );
      } catch (_) {
        error = 'Sesi hanya tersedia selama layar ini terbuka.';
      }
    } catch (e) {
      if (gen == _epoch) {
        _fail(e);
        if (e is ApiError && e.status > 0 && e.status < 500) _token = '';
      }
    } finally {
      if (gen == _epoch) {
        pending = false;
        notifyListeners();
        _schedule();
      }
    }
  }

  Future<void> refresh() async {
    if (!active || !saved || pending || _reading) return;
    final seq = ++_sequence;
    _reading = true;
    try {
      final data = await api.request('rooms/$_code', _token);
      if (active && seq == _sequence) _accept(data, animate: connected);
    } catch (e) {
      if (active && seq == _sequence) {
        _fail(e);
        if (e is ApiError && (e.status == 403 || e.status == 404)) {
          await forget(keepError: true);
        }
      }
    } finally {
      if (seq == _sequence) {
        _reading = false;
        notifyListeners();
        _schedule();
      }
    }
  }

  Future<bool> act(String action) async {
    if (!can(action)) return false;
    final current = room!, gen = _epoch;
    pending = true;
    _sequence++;
    _reading = false;
    _poll?.cancel();
    notifyListeners();
    try {
      final data = await reliable(api, 'rooms/$_code/actions', _token, {
        'action': action,
        'revision': current.revision,
        'actionId': const Uuid().v4(),
        if (action == 'ready') 'ready': !current.me.ready,
      });
      if (gen != _epoch) return false;
      if (action == 'leave') {
        await forget();
        return true;
      }
      _accept(data, animate: active && connected);
      if (!active) connected = false;
      return true;
    } catch (e) {
      if (gen == _epoch) _fail(e);
      return false;
    } finally {
      if (gen == _epoch) {
        pending = false;
        notifyListeners();
        if (!connected) {
          unawaited(refresh());
        } else {
          _schedule();
        }
      }
    }
  }

  Future<Json> social(int cursor) =>
      api.request('rooms/$_code/social?after=$cursor', _token);
  Future<Json> send(Json data) => reliable(api, 'rooms/$_code/social', _token, {
    ...data,
    'eventId': const Uuid().v4(),
  });
  Future<void> forget({bool keepError = false}) async {
    _epoch++;
    _sequence++;
    _poll?.cancel();
    _reading = false;
    pending = false;
    room = null;
    connected = false;
    _token = '';
    _code = '';
    if (!keepError) error = '';
    notifyListeners();
    try {
      await vault.write(null);
    } catch (_) {
      /* Sesi ditolak server setelah keluar. */
    }
  }

  void pause() {
    active = false;
    connected = false;
    _sequence++;
    _reading = false;
    _poll?.cancel();
  }

  void resume() {
    active = true;
    unawaited(refresh());
  }

  @override
  void dispose() {
    pause();
    _epoch++;
    api.close();
    super.dispose();
  }
}
