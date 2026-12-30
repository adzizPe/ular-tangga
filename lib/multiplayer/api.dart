import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../game/models/match_state.dart';

class ApiError implements Exception {
  const ApiError(this.status);
  final int status;
  String get message => switch (status) {
    400 => 'Periksa nama dan kode ruang.',
    401 || 403 => 'Akses ditolak. Periksa sandi room atau sambungkan kembali.',
    402 => 'Room Card tidak dapat digunakan.',
    404 => 'Ruang tidak ditemukan atau sudah berakhir.',
    409 => 'Status ruang berubah. Periksa kembali.',
    429 => 'Tunggu sebentar sebelum mencoba lagi.',
    422 => 'Data ruang tidak sesuai.',
    _ => 'Koneksi terputus. Coba sambungkan kembali.',
  };
}

abstract interface class Api {
  Future<Json> request(String path, String token, [Json? body]);
  void close();
}

class HttpsApi implements Api {
  HttpsApi(this.origin) {
    final uri = Uri.parse(origin);
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.path.isNotEmpty) {
      throw const FormatException('Origin harus HTTPS');
    }
  }
  final String origin;
  String? account;
  Future<WebSocket> live(String code, String token) async {
    final uri = Uri.parse(
      origin,
    ).replace(scheme: 'wss', path: '/api/games/snakes/rooms/$code/live');
    final socket = await WebSocket.connect(
      uri.toString(),
      headers: {HttpHeaders.authorizationHeader: 'Bearer $token'},
      customClient: _client,
    );
    socket.pingInterval = const Duration(seconds: 12);
    return socket;
  }

  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  @override
  void close() => _client.close(force: true);
  @override
  Future<Json> request(String path, String token, [Json? body]) async {
    final url = Uri.parse('$origin/api/games/snakes/$path');
    final timeout = Duration(seconds: path.contains('social') ? 7 : 8);
    Future<Json> fetch() async {
      final req = await _client.openUrl(body == null ? 'GET' : 'POST', url);
      req.followRedirects = false;
      if (account != null &&
          body != null &&
          (!path.startsWith('rooms/') || path.endsWith('/join'))) {
        req.headers.set('X-Rimba-Account', account!);
      }
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      req.headers.contentType = ContentType.json;
      if (body != null) req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close();
      if (res.statusCode != 200) {
        await res.drain<void>();
        throw ApiError(res.statusCode);
      }
      final bytes = <int>[];
      await for (final chunk in res) {
        if (bytes.length + chunk.length > 1024 * 1024) {
          throw const ApiError(422);
        }
        bytes.addAll(chunk);
      }
      final data = jsonDecode(utf8.decode(bytes));
      if (data is! Json || data.containsKey('error')) throw const ApiError(422);
      return data;
    }

    try {
      return await fetch().timeout(timeout);
    } on ApiError {
      rethrow;
    } on FormatException {
      throw const ApiError(422);
    } catch (_) {
      throw const ApiError(0);
    }
  }
}

Future<Json> reliable(Api api, String path, String token, Json body) async {
  try {
    return await api.request(path, token, body);
  } on ApiError catch (e) {
    if (e.status > 0 && e.status < 500) rethrow;
    return api.request(path, token, body);
  }
}
