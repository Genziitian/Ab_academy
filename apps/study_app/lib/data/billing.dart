import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'api.dart';

/// Where a purchase stands, for the course screen to show.
enum BuyState { idle, buying, pending, verifying }

/// Google Play Billing for one-time course purchases.
///
/// Flow: the student buys a course's Play product → Play reports it on
/// [InAppPurchase.purchaseStream] → the purchase token goes to the
/// `play-billing` Edge Function, which checks it with Google and enrols the
/// student → only then is the purchase completed (acknowledged). A purchase
/// Play reports again later (app closed mid-way, pending payment that
/// cleared, restore) goes through the same path, which is safe to repeat.
/// Unacknowledged purchases are refunded by Google after three days, so an
/// unverified purchase never costs the student anything.
class Billing extends ChangeNotifier {
  Billing._();
  static final instance = Billing._();

  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  bool available = false;
  final Map<String, ProductDetails> products = {};
  final Map<String, BuyState> state = {};

  /// Course unlocked, or a message to show; screens listen for these.
  final _events = StreamController<({String productId, String? error})>.broadcast();
  Stream<({String productId, String? error})> get events => _events.stream;

  Future<void> start() async {
    _sub ??= _iap.purchaseStream.listen(_onPurchases, onError: (_) {});
    available = await _iap.isAvailable();
    notifyListeners();
  }

  /// Loads Play's own prices for [productIds]; the app always shows these,
  /// never a price from its own database.
  Future<void> load(Set<String> productIds) async {
    if (!available) available = await _iap.isAvailable();
    if (!available || productIds.isEmpty) return;
    final res = await _iap.queryProductDetails(productIds);
    for (final p in res.productDetails) {
      products[p.id] = p;
    }
    notifyListeners();
  }

  BuyState stateOf(String productId) => state[productId] ?? BuyState.idle;

  Future<String?> buy(String productId) async {
    final me = Api.userId;
    final product = products[productId];
    if (me == null) return 'Sign in first.';
    if (product == null) return 'This course is not available to buy right now.';
    _set(productId, BuyState.buying);
    try {
      final started = await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product, applicationUserName: Api.accountHash(me)),
      );
      if (!started) _set(productId, BuyState.idle);
      return null;
    } catch (e) {
      _set(productId, BuyState.idle);
      return 'Could not open Google Play. Try again.';
    }
  }

  /// Asks Play for every course this Google account bought, and unlocks any
  /// the server has not recorded yet.
  Future<void> restore() => _iap.restorePurchases();

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      switch (p.status) {
        case PurchaseStatus.pending:
          _set(p.productID, BuyState.pending);
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verify(p);
        case PurchaseStatus.canceled:
          _stopped(p);
          await _complete(p);
        case PurchaseStatus.error:
          _events.add((
            productId: _stopped(p),
            error: p.error?.message ?? 'The purchase did not go through.',
          ));
          await _complete(p);
      }
    }
  }

  /// Frees the Buy button. On Android Play does not say which product was
  /// cancelled or failed, so it is the one being bought.
  String _stopped(PurchaseDetails p) {
    final id = p.productID.isNotEmpty
        ? p.productID
        : state.entries.where((e) => e.value == BuyState.buying).map((e) => e.key).firstOrNull ?? '';
    if (id.isNotEmpty) _set(id, BuyState.idle);
    return id;
  }

  Future<void> _verify(PurchaseDetails p) async {
    if (Api.userId == null) return; // Verified after the next sign-in.
    _set(p.productID, BuyState.verifying);
    final error = await Api.verifyPurchase(
      productId: p.productID,
      purchaseToken: p.verificationData.serverVerificationData,
    );
    _set(p.productID, BuyState.idle);
    if (error == null) {
      await _complete(p);
      _events.add((productId: p.productID, error: null));
    } else {
      // Not completed: Play delivers it again on the next launch, and
      // refunds it automatically if it is never confirmed.
      _events.add((productId: p.productID, error: error));
    }
  }

  Future<void> _complete(PurchaseDetails p) async {
    if (p.pendingCompletePurchase) {
      try {
        await _iap.completePurchase(p);
      } catch (_) {}
    }
  }

  void _set(String productId, BuyState s) {
    state[productId] = s;
    notifyListeners();
  }
}
