import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:uuid/uuid.dart';
import '../multiplayer/api.dart';
import 'storage/wallet.dart';

const packs = {'coin_100': 100, 'coin_500': 500, 'coin_1000': 1000};

class BillingScope extends InheritedNotifier<Billing> {
  const BillingScope(Billing billing, {required super.child, super.key})
    : super(notifier: billing);
  static Billing? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BillingScope>()?.notifier;
}

class Billing extends ChangeNotifier {
  Billing(this.origin, this.wallet);
  final String origin;
  final Wallet wallet;
  bool get enabled =>
      Platform.isAndroid &&
      origin.startsWith('https://') &&
      const bool.fromEnvironment('PLAY_COINS');
  late final play = InAppPurchase.instance;
  late final android = play
      .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
  final _processing = <String>{};
  StreamSubscription<List<PurchaseDetails>>? _events;
  bool _closed = false, waiting = false;
  String status = '';
  List<ProductDetails> products = [];
  String? _identity;
  Future<String> _account() async {
    if (_identity != null) return _identity!;
    const storage = FlutterSecureStorage();
    const key = 'play.coins.install';
    final saved = await storage.read(key: key);
    if (saved != null) return _identity = saved;
    final value = const Uuid().v4();
    await storage.write(key: key, value: value);
    return _identity = value;
  }

  void _report(String text, {bool busy = false}) {
    status = text;
    waiting = busy;
    if (!_closed) notifyListeners();
  }

  Future<void> start() async {
    if (!enabled) return;
    try {
      await _account();
      if (_closed) return;
      _events ??= play.purchaseStream.listen((events) {
        for (final p in events) {
          unawaited(_process(p));
        }
      }, onError: (Object e) => _report('Google Play tidak tersedia.'));
      if (!await play.isAvailable()) throw StateError('Play');
      final result = await play.queryProductDetails(packs.keys.toSet());
      products =
          result.productDetails.where((p) => packs.containsKey(p.id)).toList()
            ..sort((a, b) => packs[a.id]!.compareTo(packs[b.id]!));
      _report(products.isEmpty ? 'Produk belum tersedia.' : '');
      final previous = await android.queryPastPurchases();
      for (final p in previous.pastPurchases) {
        await _process(p);
      }
    } catch (_) {
      _report('Google Play belum dapat dihubungi.');
    }
  }

  Future<void> buy(ProductDetails p) async {
    if (!enabled || waiting || !products.contains(p)) return;
    _report('Menunggu Google Play…', busy: true);
    try {
      final ok = await play.buyConsumable(
        purchaseParam: PurchaseParam(
          productDetails: p,
          applicationUserName: await _account(),
        ),
        autoConsume: false,
      );
      if (!ok) _report('Pembelian belum dimulai.');
    } catch (_) {
      _report('Pembelian gagal dimulai.');
    }
  }

  Future<void> _process(PurchaseDetails purchase) async {
    final amount = packs[purchase.productID];
    if (amount == null || _closed) return;
    if (purchase.status == PurchaseStatus.pending) {
      _report('Pembayaran tertunda.');
      return;
    }
    if (purchase.status != PurchaseStatus.purchased &&
        purchase.status != PurchaseStatus.restored) {
      _report('Pembelian tidak selesai.');
      return;
    }
    final token = purchase.verificationData.serverVerificationData;
    if (token.isEmpty || !_processing.add(token)) return;
    HttpsApi? api;
    try {
      api = HttpsApi(origin);
      final verified = await reliable(
        api,
        'purchases/google',
        await _account(),
        {'product': purchase.productID, 'purchaseToken': token},
      );
      if (verified['product'] != purchase.productID ||
          verified['verified'] != true ||
          verified['coins'] != amount ||
          !await wallet.grant(verified['receiptId'] as String, amount)) {
        throw StateError('Receipt');
      }
      final result = await android.consumePurchase(purchase);
      if (result.responseCode != BillingResponse.ok) {
        throw StateError('Consume');
      }
      _report('$amount koin sudah masuk.');
    } catch (_) {
      _report('Verifikasi belum selesai. Periksa kembali melalui Google Play.');
    } finally {
      api?.close();
      _processing.remove(token);
    }
  }

  @override
  void dispose() {
    _closed = true;
    _events?.cancel();
    super.dispose();
  }
}
