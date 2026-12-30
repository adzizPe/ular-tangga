import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'storage/wallet.dart';

/// Android menyimpan jadwal dan pilihan izin. Hanya kirim tanggal klaim
/// dan status kalender agar pesan tetap sesuai saat game sudah ditutup.
class DailyReminders extends ValueNotifier<bool> {
  DailyReminders() : super(false);
  static const channel = MethodChannel('com.games.ulartangga/reminders');
  bool _started = false, _pending = false;
  Map<String, Object>? _last;

  Future<void> syncRewards(Wallet wallet) async {
    final data = <String, Object>{
      'coinDay': wallet['coinDay'],
      'spin': wallet['spin'],
      'giftDay': wallet['giftDay'],
      'complete': wallet['day14'] == 1,
    };
    if (mapEquals(_last, data)) return;
    _last = data;
    try {
      await channel.invokeMethod<void>('rewards', data);
    } on PlatformException {
      _last = null;
    } on MissingPluginException {
      // Tanpa layanan Android, hadiah lokal tetap berfungsi.
    }
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    await _update('start');
  }

  Future<void> refresh() async {
    if (_started) await _update('status');
  }

  Future<void> toggle() => _update('setEnabled', !value);

  Future<void> _update(String method, [bool? enabled]) async {
    if (_pending) return;
    _pending = true;
    try {
      value = await channel.invokeMethod<bool>(method, enabled) ?? false;
    } on PlatformException {
      value = false;
    } on MissingPluginException {
      value = false;
    } finally {
      _pending = false;
    }
  }
}
