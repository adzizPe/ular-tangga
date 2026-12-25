import 'package:flutter/material.dart';
import '../../ads/ads.dart';
import '../../core/assets/art.dart';
import '../../widgets/rimba.dart';

Future<void> ageScreen(BuildContext context, Ads ads) async {
  String entered = '';
  final result = await dialog<bool>(
    context,
    Builder(
      builder: (ctx) {
        return Panel('Usia pemain', [
          const Text(
            'Berapa usia Anda? Hanya kelompok usia yang disimpan di perangkat.',
            textAlign: TextAlign.center,
          ),
          gap,
          TextField(
            onChanged: (value) => entered = value,
            decoration: const InputDecoration(
              labelText: 'Usia dalam tahun',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            maxLength: 3,
          ),
          GameButton('Lanjutkan', () {
            final age = int.tryParse(entered);
            if (age != null && age >= 0 && age <= 120) {
              Navigator.pop(ctx, age >= 18);
            }
          }),
          gap,
          GameButton(
            'Lewati',
            () => Navigator.pop(ctx, false),
            skin: 'tombol-sekunder',
          ),
        ]);
      },
    ),
  );
  if (result != null) {
    ads.reset();
    await ads.sound.settings.change('adult', result);
  }
}

Future<void> help(BuildContext context) => dialog(
  context,
  Builder(
    builder: (ctx) => Panel('Cara bermain', [
      for (final (key, value) in [
        (
          'dice/dadu-6',
          'Dadu dilempar otomatis setelah 30 detik. Angka 6 memberi satu giliran lagi.',
        ),
        (
          'ladders/tangga-kayu',
          'Naik tangga atau turun dari kepala ular jika langkahmu berakhir di sana.',
        ),
        (
          'avatar',
          'Berhenti tepat di petak 100 untuk menang. Langkah berlebih memantul mundur.',
        ),
      ])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              key == 'avatar' ? avatar(0, 46) : art(key, width: 46, height: 46),
              const SizedBox(width: 12),
              Expanded(child: Text(value)),
            ],
          ),
        ),
      gap,
      GameButton('Tutup', () => Navigator.pop(ctx)),
    ]),
  ),
);

class Preferences extends StatelessWidget {
  const Preferences(this.ads, {this.reset, this.inMenu = false, super.key});
  final bool inMenu;
  final Ads ads;
  final VoidCallback? reset;
  @override
  Widget build(BuildContext context) {
    final s = ads.sound.settings;
    return ListenableBuilder(
      listenable: Listenable.merge([s, ads]),
      builder: (ctx, _) => Panel('Pengaturan', [
        for (final (name, key, value) in [
          ('Musik latar', 'music', s.music),
          ('Efek suara', 'effects', s.effects),
          ('Gerak ringan', 'light', s.light),
        ])
          Semantics(
            toggled: value,
            child: Press(
              enabled: true,
              child: TextButton(
                onPressed: () => s.change(key, !value),
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: label(name),
                        ),
                      ),
                      art(
                        'popup/sakelar-${value ? 'aktif' : 'mati'}',
                        width: 58,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        gap,
        GameButton(
          'Cara bermain',
          () => help(ctx),
          skin: 'tombol-sekunder',
          icon: Icons.help_outline,
        ),
        if (reset != null) ...[
          gap,
          GameButton(
            'Reset permainan',
            () async {
              if (await confirm(
                    ctx,
                    'Reset permainan?',
                    'Semua pion kembali ke awal.',
                    'Reset',
                  ) &&
                  ctx.mounted) {
                Navigator.pop(ctx);
                reset!();
              }
            },
            skin: 'tombol-peringatan',
            icon: Icons.restart_alt,
          ),
        ],
        if (inMenu) ...[
          gap,
          GameButton(
            'Kebijakan privasi',
            () => dialog(
              ctx,
              Builder(
                builder: (inner) => Panel('Kebijakan privasi', [
                  const Text(
                    'Ular Tangga • Azurium Digital Studio\n25 Desember 2026',
                    textAlign: TextAlign.center,
                  ),
                  gap,
                  const Text(
                    'Permainan lokal tidak memerlukan akun. Pengaturan, progres dan tanggal absensi tersimpan di perangkat sampai data aplikasi dihapus atau aplikasi dicopot. Absensi tidak dikirim ke studio.',
                  ),
                  gap,
                  const Text(
                    'Google Play dapat memeriksa pembaruan dengan informasi aplikasi dan perangkat. Iklan hanya diminta jika pemain teridentifikasi dewasa dan pemeriksaan privasi Google mengizinkannya. Google dapat memproses alamat IP, ID perangkat, interaksi dan diagnostik untuk iklan, pengukuran serta pencegahan penipuan.',
                  ),
                  gap,
                  if (ads.config.origin.isNotEmpty)
                    const Text(
                      'Mode online mengirim nama, aksi dan status ruang ke server. Token sesi disimpan secara aman. Suara hanya untuk dewasa setelah izin mikrofon dan dapat mengungkap alamat IP kepada peserta lain.',
                    ),
                  if (ads.config.origin.isEmpty)
                    const Text(
                      'Versi uji lokal ini tidak membuka ruang online atau menggunakan mikrofon. Unit iklan yang dikonfigurasi adalah unit uji.',
                    ),
                  gap,
                  const Text(
                    'Orang tua dan pemain dapat menghubungi kami untuk pertanyaan atau penghapusan data.',
                  ),
                  const SelectableText('azuriumstudio@gmail.com'),
                  gap,
                  GameButton('Selesai', () => Navigator.pop(inner)),
                ]),
              ),
            ),
            skin: 'tombol-sekunder',
          ),
        ],
        if (inMenu && ads.privacy && s.adult == true) ...[
          gap,
          GameButton('Pilihan privasi', ads.options, skin: 'tombol-sekunder'),
        ],
        gap,
        GameButton('Selesai', () => Navigator.pop(ctx)),
        Center(
          child: Press(
            enabled: true,
            child: TextButton(
              onPressed: () => showLicensePage(
                context: ctx,
                applicationName: 'Ular Tangga',
                applicationVersion: '8.0.1',
                applicationLegalese: 'Azurium Digital Studio',
              ),
              child: const Text(
                'Azurium Digital Studio',
                textAlign: TextAlign.center,
                style: TextStyle(color: gold),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
