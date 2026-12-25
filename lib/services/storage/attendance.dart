import 'package:shared_preferences/shared_preferences.dart';

/// Satu kalender per instalasi. Tanggal lokal tidak bergantung pada durasi 24 jam.
class Attendance {
  Attendance(this._db) : _days = _db.getStringList(storageKey) ?? [];

  static const storageKey = 'v1.attendance';
  static const goal = 14;
  final SharedPreferences _db;
  List<String> _days;
  int get count => _days.length;
  bool get earned => count >= goal;

  static String dateKey(DateTime date) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).toIso8601String().split('T').first;

  bool canRecord(DateTime date) =>
      !earned && (_days.isEmpty || dateKey(date).compareTo(_days.last) > 0);

  bool _writing = false;
  Future<bool> record(DateTime date) async {
    if (_writing || !canRecord(date)) return false;
    _writing = true;
    try {
      final next = [..._days, dateKey(date)];
      if (!await _db.setStringList(storageKey, next)) {
        throw StateError('Absensi belum tersimpan');
      }
      _days = next;
      return true;
    } finally {
      _writing = false;
    }
  }
}
