import 'package:flutter/material.dart';
import '../../services/storage/attendance.dart';
import '../../widgets/rimba.dart';

class CalendarButton extends StatelessWidget {
  const CalendarButton(this.count, this.onTap, {super.key});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => toolButton(
    'Absensi harian',
    Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: pine,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: gold, width: 1.6),
        boxShadow: const [
          BoxShadow(color: Colors.black38, offset: Offset(0, 3)),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(Icons.calendar_today_rounded, color: cream, size: 30),
          Positioned(
            top: 15,
            child: Text(
              '$count',
              textScaler: TextScaler.noScaling,
              style: numberStyle.copyWith(fontSize: 16, color: gold, height: 1),
            ),
          ),
        ],
      ),
    ),
    onTap,
  );
}

class AttendancePanel extends StatelessWidget {
  const AttendancePanel(this.attendance, {this.coins = 0, super.key});
  final Attendance attendance;
  final int coins;

  Widget _day(int day) {
    final done = day <= attendance.count;
    final current = day == attendance.count;
    final last = day == Attendance.goal;
    final accent = current || last;
    return Expanded(
      child: Semantics(
        label: 'Hari $day, ${done ? 'hadir' : 'belum hadir'}',
        excludeSemantics: true,
        child: Container(
          height: 53,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: current
                ? gold
                : done
                ? const Color(0xff28674e)
                : const Color(0xff0a2e27),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: accent
                  ? gold
                  : done
                  ? const Color(0xff81c48c)
                  : const Color(0xff44665b),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 23,
                child: label(
                  '$day',
                  style: numberStyle.copyWith(
                    fontSize: 17,
                    color: current ? pine : cream,
                  ),
                ),
              ),
              Icon(
                done
                    ? Icons.check_circle_rounded
                    : last
                    ? Icons.card_giftcard_rounded
                    : Icons.circle_outlined,
                size: done || last ? 17 : 9,
                color: current
                    ? pine
                    : done
                    ? const Color(0xffb4ec9e)
                    : last
                    ? gold
                    : const Color(0xff86ac9c),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _week(int start) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Hari $start–${start + 6}',
        style: strong.copyWith(color: gold, fontSize: 14),
      ),
      const SizedBox(height: 5),
      Row(children: [for (var i = start; i < start + 7; i++) _day(i)]),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final earned = attendance.earned;
    return Panel('Absensi harian', [
      Semantics(
        liveRegion: true,
        child: Text(
          earned
              ? 'Lengkap! 14 dari 14 hari'
              : 'Hadir ${attendance.count} dari 14 hari',
          style: strong.copyWith(fontSize: 18),
          textAlign: TextAlign.center,
        ),
      ),
      gap,
      if (coins > 0) ...[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.monetization_on_rounded, color: gold),
            const SizedBox(width: 6),
            Flexible(
              child: label(
                'Bonus harian +5 koin',
                style: strong.copyWith(color: gold),
              ),
            ),
          ],
        ),
        gap,
      ],
      _week(1),
      gap,
      _week(8),
      gap,
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xff352f1d),
          border: Border.all(color: gold),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.redeem_rounded, color: gold, size: 42),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    earned ? 'Hadiah hari ke-14 terbuka!' : 'Hadiah hari ke-14',
                    style: strong.copyWith(color: gold, fontSize: 13),
                  ),
                  Text(
                    'Hadiah eksklusif dari developer',
                    style: titleStyle.copyWith(fontSize: 21),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      gap,
      Text(
        earned
            ? '1 Room Card sudah masuk ke saldo. Terima kasih sudah hadir selama 14 hari!'
            : 'Hadir 14 hari untuk mendapatkan 1 Room Card. Absensi otomatis sekali sehari. Hari yang terlewat tidak menghapus progres.',
        textAlign: TextAlign.center,
      ),
      gap,
      GameButton('Kembali ke menu', () => Navigator.pop(context)),
    ]);
  }
}
