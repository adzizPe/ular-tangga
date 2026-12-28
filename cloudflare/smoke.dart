import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'package:ular_tangga/multiplayer/api.dart';
import 'package:ular_tangga/multiplayer/room.dart';
import 'package:uuid/uuid.dart';

Future<void> main() async {
  final api = HttpsApi(
    'https://ular-tangga-azurium-test.jangbinam.workers.dev',
  );
  final random = Random.secure();
  String token() => List.generate(
    24,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  final a = token(), b = token();
  final password = random.nextInt(10000).toString().padLeft(4, '0');
  try {
    var state = Room(
      await api.request('rooms', a, {
        'token': a,
        'password': password,
        'capacity': 2,
      }),
    );
    final path = 'rooms/${state.code}';
    final socket = await api.live(state.code, a);
    final frames = socket.map((v) => Room(jsonDecode(v as String)));
    final joined = frames
        .firstWhere((r) => r.members.length == 2)
        .timeout(const Duration(seconds: 10));
    state = Room(
      await api.request('$path/join', b, {
        'token': b,
        'password': password,
        'capacity': 2,
      }),
    );
    if ((await joined).seat != 0) throw StateError('Push bukan milik host');
    await socket.close();
    Future<void> action(String who, String op) async {
      final result = await api.request('$path/actions', who, {
        'action': op,
        'actionId': const Uuid().v4(),
        'revision': state.revision,
        if (op == 'ready') 'ready': true,
      });
      if (op != 'leave') state = Room(result);
    }

    await action(a, 'ready');
    await action(b, 'ready');
    await action(a, 'start');
    await action(a, 'roll');
    final peer = Room(await api.request(path, b));
    if (peer.seat != 1 ||
        peer.game?.rolls != 1 ||
        peer.game?.last?.die != state.game?.last?.die) {
      throw StateError('Status kedua pemain berbeda.');
    }
    await action(b, 'leave');
    if (Room(await api.request(path, a)).status != 'closed') {
      throw StateError('Room masih terbuka.');
    }
    stdout.writeln(
      'Klien Dart menerima snapshot yang sama dan room berhasil ditutup.',
    );
  } finally {
    api.close();
  }
}
