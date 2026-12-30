import 'services/billing.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ads/ads.dart';
import 'core/assets/art.dart';
import 'screens/main_menu/menu.dart';
import 'services/audio/sound.dart';
import 'services/storage/settings.dart';
import 'widgets/rimba.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Boot()));
}

Future<UlarTangga> initialize() async {
  final prefs = SharedPreferences.getInstance();
  final config = Config.read();
  final textures = Textures();
  LicenseRegistry.addLicense(() async* {
    for (final name in [
      'barlowcondensed-OFL',
      'cormorantgaramond-OFL',
      'jost-OFL',
      'fredoka-OFL',
      'lilitaone-OFL',
      'snakes-ladders',
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('assets/licenses/$name.txt'));
    }
  });
  return UlarTangga(Ads(Sound(Settings(await prefs)), await config), textures);
}

class Boot extends StatefulWidget {
  const Boot({super.key});
  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  bool failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load();
    });
  }

  Future<void> load() async {
    try {
      unawaited(warmArt(context).catchError((Object _) {}));
      final results = await Future.wait<Object?>([
        initialize().then((app) {
          // Menu dapat dibuka sementara papan disiapkan. Mode permainan menunggu tekstur jika perlu.
          unawaited(
            app.textures
                .load(app.ads.sound.settings.wallet.dice)
                .catchError((Object _) {}),
          );
          return app;
        }),
        Future<void>.delayed(const Duration(seconds: 3)),
      ]);
      if (mounted) runApp(results.first! as UlarTangga);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Splash(
    onRetry: failed
        ? () {
            setState(() => failed = false);
            load();
          }
        : null,
  );
}

class Splash extends StatelessWidget {
  const Splash({this.onRetry, super.key});
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Jungle(
    Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            art('mainmenu/judul-ular-tangga', width: 310, label: 'Ular Tangga'),
            gap,
            art(
              'mainmenu/ilustrasi-menu',
              height: MediaQuery.sizeOf(context).height.clamp(300, 780) * .36,
            ),
            const SizedBox(height: 24),
            if (onRetry != null)
              GameButton('Coba lagi', onRetry)
            else ...[
              const SizedBox.square(
                dimension: 34,
                child: CircularProgressIndicator(
                  strokeWidth: 3.5,
                  color: gold,
                  backgroundColor: pine,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class UlarTangga extends StatefulWidget {
  const UlarTangga(this.ads, this.textures, {super.key});
  final Ads ads;
  final Textures textures;
  @override
  State<UlarTangga> createState() => _UlarTanggaState();
}

class _UlarTanggaState extends State<UlarTangga> with WidgetsBindingObserver {
  Ads get ads => widget.ads;
  Sound get sound => ads.sound;
  late final billing = Billing(ads.config.origin, sound.settings.wallet);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    billing.start();
    sound.settings.addListener(sound.sync);
    sound.sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    sound.foreground = ads.foreground = state == AppLifecycleState.resumed;
    sound.sync();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    billing.dispose();
    sound.settings.removeListener(sound.sync);
    sound.foreground = false;
    sound.sync();
    ads.dispose();
    widget.textures.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    builder: (context, child) => ListenableBuilder(
      listenable: sound.settings.wallet,
      builder: (_, body) => Costume(
        sound.settings.wallet['b'],
        sound.settings.wallet.dice,
        child: body!,
      ),
      child: BillingScope(
        billing,
        child: SoundScope(sound, child: UpdateGate(child: child!)),
      ),
    ),
    title: 'Ular Tangga',
    debugShowCheckedModeBanner: false,
    locale: const Locale('id'),
    supportedLocales: const [Locale('id')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      brightness: Brightness.dark,
      fontFamily: 'Fredoka',
      scaffoldBackgroundColor: pine,
      colorScheme: ColorScheme.fromSeed(
        seedColor: gold,
        brightness: Brightness.dark,
        primary: gold,
        surface: pine,
      ),
      textTheme: ThemeData.dark().textTheme.apply(
        fontFamily: 'Fredoka',
        bodyColor: cream,
        displayColor: cream,
      ),
    ),
    home: Menu(ads, widget.textures),
  );
}

class UpdateGate extends StatefulWidget {
  const UpdateGate({required this.child, super.key});
  final Widget child;
  static const channel = MethodChannel('com.games.ulartangga/play');
  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> with WidgetsBindingObserver {
  int version = 0;
  bool checking = false, failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  Future<void> check() async {
    if (checking) return;
    checking = true;
    try {
      final next = await UpdateGate.channel
          .invokeMethod<int>('check')
          .timeout(const Duration(seconds: 6));
      if (mounted && next != null && next != version) {
        setState(() => version = next);
      }
    } on Exception {
      // Tetap dapat bermain offline jika Play belum memberi hasil.
    } finally {
      checking = false;
    }
  }

  Future<void> open() async {
    bool opened = false;
    try {
      opened = await UpdateGate.channel.invokeMethod<bool>('store') ?? false;
    } on Exception {
      opened = false;
    }
    if (mounted) setState(() => failed = !opened);
  }

  @override
  Future<bool> didPopRoute() async => version > 0;
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ExcludeFocus(
        excluding: version > 0,
        child: ExcludeSemantics(
          excluding: version > 0,
          child: IgnorePointer(ignoring: version > 0, child: widget.child),
        ),
      ),
      if (version > 0)
        Material(
          color: const Color(0xed05201a),
          child: SafeArea(
            child: Panel('Pembaruan wajib', [
              const Icon(Icons.system_update_rounded, color: gold, size: 56),
              gap,
              const Text(
                'Versi baru Ular Tangga tersedia. Perbarui lewat Google Play untuk melanjutkan.',
                textAlign: TextAlign.center,
              ),
              if (failed)
                const Text(
                  'Google Play tidak dapat dibuka. Cari Ular Tangga di Play Store.',
                ),
              gap,
              GameButton(
                'Perbarui sekarang',
                open,
                icon: Icons.download_rounded,
              ),
              gap,
              GameButton('Periksa lagi', check, skin: 'tombol-sekunder'),
            ], close: false),
          ),
        ),
    ],
  );
}
