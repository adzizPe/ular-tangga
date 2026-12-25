import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ular_tangga/game/models/match_state.dart';
import 'package:ular_tangga/multiplayer/api.dart';
import 'package:ular_tangga/multiplayer/session.dart';

class Memory implements Vault {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? v) async {
    value = v;
  }
}

class Reference implements Api {
  Reference(this.process)
    : lines = StreamIterator(
        process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      );
  final Process process;
  final StreamIterator<String> lines;
  bool lose = false;
  @override
  Future<Json> request(String path, String token, [Json? body]) async {
    process.stdin.writeln(
      jsonEncode({'path': path, 'token': token, 'body': body}),
    );
    if (!await lines.moveNext()) throw StateError('Fixture berhenti');
    final data = jsonDecode(lines.current) as Json;
    if (data.containsKey('statusCode')) throw ApiError(data['statusCode']);
    if (lose) {
      lose = false;
      throw const ApiError(0);
    }
    return data;
  }

  @override
  void close() {}
}

void main() {
  test('tolak HTTP, userinfo dan host kosong', () {
    for (final uri in [
      'http://example.org',
      'https://name@example.org',
      'https:///',
    ]) {
      expect(() => HttpsApi(uri), throwsFormatException);
    }
  });
  final env = Platform.environment;
  final site = env['SNAKES_SITE'], backend = env['SNAKES_BACKEND'];
  group(
    'Referensi baca saja',
    () {
      late Reference api;
      setUp(() async {
        api = Reference(
          await Process.start('node', ['tool/reference.mjs', site!, backend!]),
        );
      });
      tearDown(() async {
        await api.process.stdin.close();
        await api.process.exitCode;
      });
      test('5400 hasil Dart sama dengan website dan backend', () async {
        final data = await api.request('compare', '');
        int j = 0;
        for (int n = 2; n <= 4; n++) {
          for (int s = 0; s < n; s++) {
            for (int x = 0; x < 100; x++) {
              for (int d = 1; d <= 6; d++) {
                final next = MatchState(
                  List.filled(n, 0)..[s] = x,
                  turn: s,
                ).roll(d);
                expect([next.toJson(), next.last!.path], data['out'][j++]);
              }
            }
          }
        }
        expect(j, 5400);
      });
      test(
        'dua klien, respons hilang, bonus, emote, putus, timeout dan keluar',
        () async {
          final mem = Memory();
          final a = Online(api, mem, automatic: false),
              b = Online(api, Memory(), automatic: false);
          await a.enter('create', 'A', 2);
          await b.enter('join', 'B', 2, code: a.room!.code);
          await a.refresh();
          await a.act('ready');
          await b.act('ready');
          await a.refresh();
          expect(b.can('start'), false);
          expect(await a.act('start'), true);
          await b.refresh();
          int replay = 0;
          b.onRoll = (_) => replay++;
          api.lose = true;
          final first = a.act('roll');
          expect(await a.act('roll'), false);
          expect(await first, true);
          expect(a.room!.game!.rolls, 1);
          expect(a.can('roll'), true);
          await b.refresh();
          expect(replay, 1);
          final old = b.room!.revision;
          await a.send({'kind': 'emote', 'emote': 'keren'});
          expect((await b.social(0))['events'].first['emote'], 'keren');
          await b.refresh();
          expect(old, b.room!.revision);
          b.pause();
          await a.act('roll');
          b.active = true;
          await b.refresh();
          expect(replay, 1);
          expect(b.can('roll'), true);
          await api.request('advance', '');
          await b.refresh();
          expect(b.can('roll'), false);
          final resumed = Online(api, mem, automatic: false);
          resumed.onRoll = (_) => replay++;
          await resumed.restore();
          expect(resumed.room!.game!.rolls, 2);
          expect(replay, 1);
          expect(await resumed.act('leave'), true);
          await b.refresh();
          expect(b.room!.status, 'closed');
          a.dispose();
          b.dispose();
          resumed.dispose();
        },
      );
      test(
        'pencarian publik, kemenangan, hanya host kembali ke lobi',
        () async {
          final host = Online(api, Memory(), automatic: false),
              guest = Online(api, Memory(), automatic: false);
          await host.enter('match', 'A', 2);
          await guest.enter('match', 'B', 2);
          expect(guest.room!.code, host.room!.code);
          await host.act('ready');
          await guest.act('ready');
          await host.refresh();
          await host.act('start');
          await api.request('finish', '');
          await host.refresh();
          await guest.refresh();
          expect(await host.act('roll'), true);
          await guest.refresh();
          expect(guest.room!.game!.winner, 0);
          expect(await guest.act('rematch'), false);
          expect(await host.act('rematch'), true);
          await guest.refresh();
          expect(guest.room!.status, 'lobby');
          expect(guest.room!.game, isNull);
          expect(guest.room!.members.every((m) => !m.ready), true);
          host.dispose();
          guest.dispose();
        },
      );
    },
    skip: site == null || backend == null
        ? 'Atur SNAKES_SITE dan SNAKES_BACKEND'
        : false,
  );
}
