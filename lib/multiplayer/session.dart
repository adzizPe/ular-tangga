import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';
import '../game/models/match_state.dart';
import 'api.dart';
import 'arena.dart';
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
  String? _pin, _receipt;
  String? get hostPin =>
      room?.owner == true && room?.status == 'lobby' ? _pin : null;
  Future<bool> Function(String receipt)? charge;
  Future<bool> Function()? _redeem;
  void Function()? voiceUpdate;
  bool _charging = false;
  Future<void> _bill() async {
    final id = _receipt;
    if (id == null || _charging) return;
    _charging = true;
    try {
      final ok = charge != null
          ? await charge!(id)
          : await _redeem?.call() ?? false;
      if (id != _receipt) return;
      if (ok) {
        _receipt = null;
      } else if (active) {
        error = 'Room Card belum berhasil dipotong.';
        notifyListeners();
      }
    } finally {
      _charging = false;
    }
  }

  bool get saved => _code.isNotEmpty;
  bool can(String action) =>
      active && connected && !pending && room?.allows(action) == true;
  WebSocket? _socket;
  bool _opening = false;
  int _link = 0;
  DateTime _nextTry = DateTime.fromMillisecondsSinceEpoch(0);
  bool get live =>
      _socket != null || api is ArenaApi && (api as ArenaApi).liveConnected;
  int waiting = 0, waitSize = 0;
  Timer? _search;
  void Function(int seat, String key, int id)? onEmote;

  void _disconnect() {
    _link++;
    if (api is ArenaApi) (api as ArenaApi).disconnect();
    _opening = false;
    final old = _socket;
    _socket = null;
    old?.close();
    _nextTry = DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<void> _connect() async {
    final client = api;
    if (client is! HttpsApi ||
        _code.length != 8 ||
        live ||
        _opening ||
        DateTime.now().isBefore(_nextTry)) {
      return;
    }
    if (client is ArenaApi) {
      client.connect(
        _code,
        _token,
        (data) {
          if (!active || !saved) return;
          if (data['voiceUpdate'] == true) {
            voiceUpdate?.call();
            return;
          }
          if (data.containsKey('emote')) {
            onEmote?.call(data['seat'], data['emote'], data['id']);
            return;
          }
          if (data['code'] != _code) return;
          try {
            _accept(data, animate: connected);
            notifyListeners();
            if (!pending) _schedule();
          } catch (_) {
            unawaited(refresh());
          }
        },
        () {
          if (active && saved && !pending) unawaited(refresh());
        },
      );
      return;
    }
    final link = ++_link;
    _opening = true;
    void lost() {
      if (link != _link) return;
      _disconnect();
      _nextTry = DateTime.now().add(const Duration(seconds: 10));
      if (active && saved && !pending) unawaited(refresh());
    }

    try {
      final ws = await client.live(_code, _token);
      if (link != _link || !active || !saved) {
        await ws.close();
        return;
      }
      _opening = false;
      _socket = ws;
      ws.listen(
        (raw) {
          if (link != _link || !active) return;
          try {
            final data = jsonDecode(raw as String) as Json;
            if (data['voiceUpdate'] == true) {
              voiceUpdate?.call();
              return;
            }
            if (data.containsKey('emote')) {
              onEmote?.call(data['seat'], data['emote'], data['id']);
              return;
            }
            if (data['code'] != _code ||
                data['revision'] < (room?.revision ?? 0)) {
              return;
            }
            _accept(data, animate: connected);
            notifyListeners();
            if (!pending) _schedule();
          } catch (_) {
            lost();
          }
        },
        onDone: lost,
        onError: (Object _) => lost(),
        cancelOnError: true,
      );
    } catch (_) {
      lost();
    }
  }

  void _schedule() {
    _poll?.cancel();
    if (active && automatic && saved && room?.status != 'closed') {
      if (connected) unawaited(_connect());
      _poll = Timer(
        Duration(
          milliseconds: !connected
              ? 2000
              : live
              ? 9000
              : 850,
        ),
        refresh,
      );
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
      _pin = data['hostPin'];
      _receipt = data['receipt'];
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
    // Sesi dapat dipulihkan sesudah pemain lain sudah menutup pertandingan.
    // Hanya room yang benar-benar pernah mulai memiliki data permainan.
    if (next.owner && !next.public && next.game != null) {
      unawaited(_bill());
    }
    final game = next.game, prev = old?.game;
    if (animate &&
        next.status != 'closed' &&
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
    String? kind,
    int? size,
    Future<bool> Function()? redeem,
  }) async {
    if (!active || pending || saved) return;
    if (password != null &&
        (!RegExp(r'^[0-9]{1,4}$').hasMatch(password) ||
            operation != 'join' && redeem == null && charge == null ||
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
        'kind': ?kind,
        'size': ?size,
        'name': name.trim(),
        'capacity': capacity,
        'token': _token,
      });
      if (gen != _epoch) return;
      if (data['waiting'] is int) {
        waiting = data['waiting'];
        waitSize = data['size'];
        _search?.cancel();
        _search = Timer(
          const Duration(seconds: 4),
          () => enter(operation, name, capacity, kind: kind, size: size),
        );
        return;
      }
      waiting = 0;
      if (data['eliminated'] == true) {
        error = 'Turnamen pekan ini selesai untukmu.';
        return;
      }
      if (operation == 'join' && code != data['code']) {
        throw const ApiError(422);
      }
      if (password != null) {
        final snapshot = Room(data);
        if (!RegExp(r'^[0-9]{8}$').hasMatch(snapshot.code) ||
            snapshot.status != 'lobby') {
          throw const ApiError(422);
        }
        if (operation == 'create' && snapshot.owner) {
          _receipt = const Uuid().v4();
          _pin = password;
          _redeem = redeem;
        }
        if (gen != _epoch) return;
      }
      _accept(data, animate: false);
      try {
        await vault.write(
          jsonEncode({
            'code': _code,
            'token': _token,
            'origin': _origin,
            'hostPin': ?_pin,
            'receipt': ?_receipt,
          }),
        );
      } catch (_) {
        error = 'Sesi hanya tersedia selama layar ini terbuka.';
      }
    } catch (e) {
      if (gen == _epoch) {
        waiting = 0;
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
        if (live && e is ApiError && e.status == 0) return;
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
      // Sinyal penutupan lewat WebSocket bisa mendahului balasan HTTPS.
      if (gen != _epoch) return action == 'leave' && !saved;
      if (action == 'leave') {
        await forget();
        return true;
      }
      _accept(data, animate: active && connected);
      if (!active) connected = false;
      return true;
    } catch (e) {
      if (gen != _epoch) return action == 'leave' && !saved;
      if (action == 'leave' &&
          e is ApiError &&
          (e.status == 403 || e.status == 404)) {
        await forget();
        return true;
      }
      _fail(e);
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
  Future<void> cancelSearch(String name) async {
    _search?.cancel();
    waiting = 0;
    try {
      await api.request('cancel', _token, {'name': name});
    } catch (_) {}
    if (active) await forget();
  }

  Future<void> forget({bool keepError = false}) async {
    _search?.cancel();
    waiting = 0;
    _disconnect();
    _epoch++;
    _sequence++;
    _poll?.cancel();
    _reading = false;
    pending = false;
    _pin = null;
    _receipt = null;
    _redeem = null;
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
    _search?.cancel();
    waiting = 0;
    _disconnect();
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
