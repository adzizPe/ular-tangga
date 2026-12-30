// Jalankan dari akar proyek setelah npm ci di server.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:ular_tangga/multiplayer/room.dart';

Future<void> main() async {
  final server = await Process.start('node', [
    '--input-type=module',
    '-e',
    "import {createArena} from './index.mjs';const {http}=createArena(':memory:');http.listen(0,'127.0.0.1',()=>console.log(http.address().port));",
  ], workingDirectory: 'server');
  final client = HttpClient();
  final rng = Random.secure();
  String token(int n) =>
      List.generate(n, (_) => rng.nextInt(16).toRadixString(16)).join();
  final keys = [token(48), token(48)];
  io.Socket? socket;
  try {
    final port = await server.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first
        .timeout(const Duration(seconds: 10));
    final origin = 'http://127.0.0.1:$port';
    Future<Room> join(int i) async {
      final request = await client.postUrl(
        Uri.parse('$origin/api/games/snakes/match'),
      );
      request.headers.set('Authorization', 'Bearer ${keys[i]}');
      request.headers.set('X-Rimba-Account', token(64));
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({'name': 'Lokal $i', 'capacity': 2, 'kind': 'ranked'}),
      );
      final response = await request.close();
      if (response.statusCode != 200) {
        throw StateError('HTTP ${response.statusCode}');
      }
      return Room(jsonDecode(await response.transform(utf8.decoder).join()));
    }

    final first = await join(0);
    if (first.status != 'lobby' || !first.public) {
      throw StateError('Antrean tidak sesuai');
    }
    final waiting = Completer<void>(),
        start = Completer<Room>(),
        closed = Completer<Room>(),
        ack = Completer<Room>();
    socket = io.io(
      origin,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableForceNew()
          .disableAutoConnect()
          .setAuth({'code': first.code, 'token': keys.first})
          .build(),
    );
    socket.on('update', (raw) {
      final room = Room(Map<String, dynamic>.from(raw));
      if (room.status == 'lobby' && !waiting.isCompleted) waiting.complete();
      if (room.status == 'playing' && !start.isCompleted) start.complete(room);
      if (room.status == 'closed' && !closed.isCompleted) closed.complete(room);
    });
    socket.connect();
    const timeout = Duration(seconds: 8);
    await waiting.future.timeout(timeout);
    final second = await join(1);
    final game = await start.future.timeout(timeout);
    if (!game.allows('roll') || second.seat != 1 || second.code != game.code) {
      throw StateError('Pasangan tidak sesuai');
    }
    socket.emitWithAck('action', {
      'action': 'roll',
      'actionId': token(32),
      'revision': game.revision,
    }, ack: (data) => ack.complete(Room(Map<String, dynamic>.from(data))));
    final next = await ack.future.timeout(timeout);
    if (next.game?.rolls != 1 || next.game?.last?.player != 0) {
      throw StateError('Gerak tidak valid');
    }
    final leave = await client.postUrl(
      Uri.parse('$origin/api/games/snakes/rooms/${second.code}/actions'),
    );
    leave.headers.set('Authorization', 'Bearer ${keys.last}');
    leave.headers.contentType = ContentType.json;
    leave.write(
      jsonEncode({
        'action': 'leave',
        'actionId': token(32),
        'revision': next.revision,
      }),
    );
    final response = await leave.close();
    await response.drain<void>();
    final end = await closed.future.timeout(timeout);
    if (response.statusCode != 200 ||
        end.allows('roll') ||
        end.deadline != null) {
      throw StateError('Room masih aktif setelah pemain kedua keluar.');
    }
    stdout.writeln(
      'Dart + Node.js lulus. Pemain bertemu, melempar dadu dan menerima penutupan lewat Socket.IO.',
    );
  } finally {
    socket?.dispose();
    client.close(force: true);
    server.kill();
    await server.exitCode;
  }
}
