import 'package:flutter/services.dart';
import '../../services/storage/wallet.dart';
import '../../services/audio/sound.dart';
import 'package:flutter/material.dart';
import '../../ads/ads.dart';
import '../main_menu/shop.dart';
import '../../core/assets/art.dart';
import '../../widgets/rimba.dart';

Future<bool> approveRoomVoice(BuildContext context, Ads ads) async {
  final settings = ads.sound.settings;
  if (settings.roomVoice) return true;
  try {
    final ok = await Sound.channel.invokeMethod<bool>('approveVoice');
    if (!context.mounted || ok != true) return false;
    await settings.change('roomVoice', true);
    return true;
  } on PlatformException catch (e) {
    if (context.mounted) {
      notice(
        context,
        e.code == 'NO_LOCK'
            ? 'Atur kunci layar Android untuk mengizinkan obrolan suara.'
            : 'Android belum bisa memverifikasi izin suara.',
      );
    }
  } on MissingPluginException {
    if (context.mounted) {
      notice(context, 'Verifikasi perangkat tidak tersedia.');
    }
  }
  return false;
}

Future<void> help(BuildContext context, {Ads? ads}) => dialog(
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

class _Gift extends StatelessWidget {
  const _Gift(this.wallet);
  final Wallet wallet;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: wallet,
    builder: (_, child) {
      final used = wallet.claimedGift;
      return Press(
        enabled: !used,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: used ? Colors.white24 : gold, width: 1.5),
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: used
                  ? const [Color(0xff164137), pine]
                  : const [
                      Color(0xff743623),
                      Color(0xff93431b),
                      Color(0xff55241e),
                    ],
            ),
          ),
          child: TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              foregroundColor: cream,
              overlayColor: gold,
            ),
            onPressed: used
                ? null
                : () async {
                    final ok = await wallet.claimGift();
                    if (context.mounted && !ok && !wallet.claimedGift) {
                      notice(context, 'Gagal menyimpan hadiah. Coba lagi.');
                    }
                  },
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Transform.rotate(
                      angle: -.12,
                      child: art('store/card', width: 44, height: 44),
                    ),
                    const Positioned(
                      top: -2,
                      right: -3,
                      child: Icon(Icons.auto_awesome, size: 16, color: gold),
                    ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        used ? 'Hadiah diklaim' : 'Hadiah harian',
                        style: strong.copyWith(color: gold, fontSize: 12),
                      ),
                      Text(
                        used ? 'Kembali besok' : '1 Room Card gratis',
                        style: titleStyle.copyWith(fontSize: 17),
                      ),
                    ],
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: used ? Colors.white12 : gold,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 7,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          used ? Icons.check_rounded : Icons.redeem_rounded,
                          color: used ? gold : pine,
                          size: 18,
                        ),
                        if (!used)
                          Text(
                            'Klaim',
                            style: strong.copyWith(color: pine, fontSize: 13),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class Preferences extends StatelessWidget {
  const Preferences(this.ads, {this.reset, this.inMenu = false, super.key});
  final bool inMenu;
  final Ads ads;
  final VoidCallback? reset;
  @override
  Widget build(BuildContext context) {
    final s = ads.sound.settings;
    return ListenableBuilder(
      listenable: Listenable.merge([s, ads, s.reminders]),
      builder: (ctx, _) => Panel('Pengaturan', [
        for (final (name, key, value) in [
          ('Musik latar', 'music', s.music),
          ('Efek suara', 'effects', s.effects),
          ('Izin suara Room Teman', 'roomVoice', s.roomVoice),
          ('Pengingat harian', 'reminders', s.reminders.value),
        ])
          Semantics(
            toggled: value,
            child: Press(
              enabled: true,
              child: TextButton(
                onPressed: () async {
                  if (key == 'reminders') {
                    await s.reminders.toggle();
                  } else if (key == 'roomVoice' && !value) {
                    await approveRoomVoice(ctx, ads);
                  } else {
                    await s.change(key, !value);
                  }
                },
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: key == 'reminders'
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Flexible(child: label(name)),
                                    Flexible(
                                      child: label(
                                        'Sekitar pukul 18.00',
                                        style: strong.copyWith(
                                          fontSize: 13,
                                          color: gold,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : label(name),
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
          () => help(ctx, ads: ads),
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
        if (inMenu && ads.privacy) ...[
          gap,
          GameButton('Pilihan privasi', ads.options, skin: 'tombol-sekunder'),
        ],
        gap,
        if (inMenu) ...[ShopLinks(ads), gap],
        _Gift(s.wallet),
        gap,
        GameButton(
          'Keluar',
          () async {
            if (await confirm(
                  ctx,
                  'Keluar dari game?',
                  'Tutup aplikasi Ular Tangga?',
                  'Ya, keluar',
                ) &&
                ctx.mounted) {
              await SystemNavigator.pop();
            }
          },
          icon: Icons.exit_to_app_rounded,
          skin: 'tombol-peringatan',
        ),
        const Padding(
          padding: EdgeInsets.only(top: 14),
          child: Center(
            child: Text(
              'Azurium Digital Studio',
              textAlign: TextAlign.center,
              style: TextStyle(color: gold),
            ),
          ),
        ),
      ]),
    );
  }
}
