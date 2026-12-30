import 'dart:async';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../game/models/match_state.dart';
import 'api.dart';

const arenaOrigin = String.fromEnvironment(
  'RIMBA_ORIGIN',
  defaultValue: 'https://rimba.129-226-88-24.sslip.io',
);
String tokenHex(int bytes) {
  final random = Random.secure();
  return List.generate(
    bytes,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

class ArenaApi extends HttpsApi {
  ArenaApi() : super(arenaOrigin);
  static Future<String>? _loading;
  static Future<String> _account() async {
    const storage = FlutterSecureStorage();
    const key = 'rimba.account.v1';
    final old = await storage.read(key: key);
    if (old != null) return old;
    final secret = tokenHex(32);
    await storage.write(key: key, value: secret);
    return secret;
  }

  static Future<bool> available() async {
    final api = ArenaApi();
    try {
      final r = await api
          .request('health', '')
          .timeout(const Duration(seconds: 2));
      return r['arena'] == 9;
    } catch (_) {
      return false;
    } finally {
      api.close();
    }
  }

  static Future<Json> standings(String name) async {
    final api = ArenaApi();
    try {
      return await api.request('profile', tokenHex(24), {'name': name});
    } finally {
      api.close();
    }
  }

  io.Socket? _io;
  bool get liveConnected => _io?.connected == true;
  void connect(
    String code,
    String token,
    void Function(Json) receive,
    void Function() lost,
  ) {
    if (_io != null) return;
    final socket = _io = io.io(
      origin,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableForceNew()
          .disableAutoConnect()
          .setAuth({'code': code, 'token': token})
          .build(),
    );
    socket.on('update', (data) {
      if (data is Map) receive(Json.from(data));
    });
    socket.onDisconnect((_) {
      if (_io == socket) lost();
    });
    socket.connect();
  }

  void disconnect() {
    final socket = _io;
    _io = null;
    socket?.dispose();
  }

  @override
  Future<Json> request(String path, String token, [Json? body]) async {
    if (body != null &&
        !path.endsWith('/actions') &&
        !path.endsWith('/social')) {
      try {
        account = await (_loading ??= _account());
      } catch (_) {
        _loading = null;
        throw const ApiError(0);
      }
    }
    if (path.endsWith('/actions') &&
        liveConnected &&
        body?['action'] != 'leave') {
      final ack = Completer<Json>();
      _io!.emitWithAck(
        'action',
        body,
        ack: (data) {
          if (!ack.isCompleted && data is Map) ack.complete(Json.from(data));
        },
      );
      try {
        final reply = await ack.future.timeout(
          const Duration(milliseconds: 1800),
        );
        if (reply['error'] is int) throw ApiError(reply['error']);
        return reply;
      } on TimeoutException {
        // Lanjut lewat HTTPS dengan actionId yang sama agar dadu tidak dilempar dua kali.
      }
    }
    return super.request(path, token, body);
  }

  @override
  void close() {
    disconnect();
    super.close();
  }
}
