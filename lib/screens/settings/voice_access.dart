import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/storage/settings.dart';
import '../../widgets/rimba.dart';

// Periksa tanggal hanya di memori. Tidak ada tanggal yang dikirim ke
// penyimpanan, server pertandingan, atau layanan iklan.
bool? adultForVoice(String digits, DateTime today) {
  if (!RegExp(r'^[0-9]{8}$').hasMatch(digits)) return null;
  final day = int.parse(digits.substring(0, 2));
  final month = int.parse(digits.substring(2, 4));
  final year = int.parse(digits.substring(4));
  final birth = DateTime.utc(year, month, day);
  final now = DateTime.utc(today.year, today.month, today.day);
  if (birth.day != day ||
      birth.month != month ||
      year < today.year - 120 ||
      birth.isAfter(now)) {
    return null;
  }
  return !DateTime.utc(year + 18, month, day).isAfter(now);
}

Future<void> manageVoice(BuildContext context, Settings settings) async {
  final current = settings.voiceAccess;
  final choice = await dialog<VoiceAccess>(
    context,
    Builder(
      builder: (ctx) => Panel('Obrolan suara', [
        const Icon(Icons.family_restroom_rounded, size: 42, color: gold),
        gap,
        const Text(
          'Pengaturan untuk orang dewasa',
          style: strong,
          textAlign: TextAlign.center,
        ),
        gap,
        const Text(
          'Pilih di mana pemain boleh mengobrol di perangkat ini. Di Cari Lawan dan Tim 2 vs 2, pemain bisa berbicara dengan orang yang belum dikenal.',
          textAlign: TextAlign.center,
        ),
        gap,
        if (current == VoiceAccess.off)
          const Text(
            'Mikrofon tetap mati sampai pemain memilih Gabung.',
            textAlign: TextAlign.center,
          ),
        gap,
        for (final (option, label, icon) in [
          (VoiceAccess.friends, 'Hanya Room Teman', Icons.group_rounded),
          (VoiceAccess.all, 'Semua mode online', Icons.public_rounded),
          if (current != VoiceAccess.off)
            (VoiceAccess.off, 'Nonaktifkan obrolan', Icons.mic_off_rounded),
        ]) ...[
          GameButton(
            option == current ? '$label • Aktif' : label,
            option == current ? null : () => Navigator.pop(ctx, option),
            icon: icon,
            skin: option == VoiceAccess.off
                ? 'tombol-peringatan'
                : 'tombol-utama',
          ),
          gap,
        ],
        GameButton('Batal', () => Navigator.pop(ctx), skin: 'tombol-sekunder'),
      ]),
    ),
  );
  if (!context.mounted || choice == null) return;
  // Mempersempit atau mencabut akses selalu bisa dilakukan langsung.
  if (current == VoiceAccess.off || choice == VoiceAccess.all) {
    final ok = await dialog<bool>(context, _AdultCheck(choice));
    if (!context.mounted || ok != true) return;
  }
  final saved = await settings.setVoiceAccess(choice);
  if (!saved && context.mounted) {
    notice(context, 'Akses suara belum tersimpan. Silakan coba lagi.');
  }
}

class _AdultCheck extends StatefulWidget {
  const _AdultCheck(this.choice);
  final VoiceAccess choice;
  @override
  State<_AdultCheck> createState() => _AdultCheckState();
}

class _AdultCheckState extends State<_AdultCheck> {
  final date = TextEditingController();
  bool invalid = false, denied = false;

  @override
  void dispose() {
    date.dispose();
    super.dispose();
  }

  void submit() {
    final result = adultForVoice(date.text, DateTime.now());
    if (result == null) {
      setState(() => invalid = true);
      return;
    }
    date.clear();
    if (result) {
      Navigator.pop(context, true);
    } else {
      setState(() => denied = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (denied) {
      return Panel('Akses belum aktif', [
        const Text(
          'Kamu tetap bisa bermain dan mengirim emote.',
          textAlign: TextAlign.center,
        ),
        gap,
        GameButton('Kembali', () => Navigator.pop(context, false)),
      ], close: false);
    }
    return Panel('Akses suara', [
      Text(
        widget.choice == VoiceAccess.all
            ? 'Semua mode online'
            : 'Hanya Room Teman',
        style: strong.copyWith(color: gold),
        textAlign: TextAlign.center,
      ),
      gap,
      const Text(
        'Untuk orang dewasa yang mengatur obrolan, masukkan tanggal lahir Anda satu kali.',
        textAlign: TextAlign.center,
      ),
      gap,
      TextField(
        controller: date,
        keyboardType: TextInputType.number,
        enableSuggestions: false,
        autocorrect: false,
        enableIMEPersonalizedLearning: false,
        autofillHints: null,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(8),
        ],
        decoration: InputDecoration(
          labelText: 'Tanggal lahir',
          helperText: 'DDMMYYYY • hari, bulan, tahun',
          errorText: invalid ? 'Periksa tanggal dan format 8 digit.' : null,
        ),
        onSubmitted: (_) => submit(),
      ),
      gap,
      const Text(
        'Tanggal diperiksa di HP ini tanpa disimpan. Hanya pilihan akses yang diingat.',
        textAlign: TextAlign.center,
      ),
      gap,
      GameButton('Simpan akses', submit),
      gap,
      GameButton(
        'Batal',
        () => Navigator.pop(context, false),
        skin: 'tombol-sekunder',
      ),
    ]);
  }
}
