import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../../config/env.dart';
import '../../l10n/strings.dart';
import 'repositories.dart';
import 'supabase_client.dart';

/// How Google's purchase sheet ended.
sealed class PlayOutcome {
  const PlayOutcome();
}

/// Paid through Google Play, and confirmed by our server.
class PaidWithPlay extends PlayOutcome {
  const PaidWithPlay();
}

/// The student picked BillDesk on Google's choice screen. [token] goes with
/// the order so the server can report the sale to Google.
class ChoseBillDesk extends PlayOutcome {
  const ChoseBillDesk(this.token);
  final String token;
}

/// Google Play Billing with user choice billing: in India, Google shows its
/// own screen offering Google Play and BillDesk side by side. The app never
/// draws that choice itself, and never offers BillDesk without it.
///
/// BillDesk appears only once the app is enrolled in Play Console →
/// Monetization settings → Alternative billing. Built without
/// [Env.billDesk], every purchase goes through Google Play.
abstract final class PlayStore {
  static StreamSubscription<List<PurchaseDetails>>? _purchases;
  static StreamSubscription<GooglePlayUserChoiceDetails>? _choices;
  static Future<void>? _starting;
  static ({String productId, Completer<PlayOutcome> done})? _active;

  static bool get _supported =>
      Api.isReady &&
      Env.inAppPurchase &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  static InAppPurchase get _iap => InAppPurchase.instance;

  static InAppPurchaseAndroidPlatformAddition get _android => _iap
      .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();

  /// Listens for purchases from launch, and unlocks any that finished while
  /// the app was closed. Call again after sign-in; never throws.
  static Future<void> sync() async {
    if (!_supported) return;
    try {
      await _start();
      if (Api.currentUserId != null) await _iap.restorePurchases();
    } catch (e) {
      debugPrint('Play Billing: $e');
    }
  }

  static Future<void> _start() => _starting ??= () async {
    _purchases ??= _iap.purchaseStream.listen(_onPurchases);
    _choices ??= _android.userChoiceDetailsStream.listen((choice) {
      final active = _active;
      if (active == null || active.done.isCompleted) return;
      active.done.complete(ChoseBillDesk(choice.externalTransactionToken));
    });
    if (Env.billDesk) {
      await _android.setBillingChoice(BillingChoiceMode.userChoiceBilling);
    }
  }();

  /// Opens Google's purchase sheet. Throws [CheckoutException] with a message
  /// for the student when nothing was bought.
  static Future<PlayOutcome> buy(String productId) async {
    final user = Api.currentUserId;
    if (!_supported || user == null) {
      throw CheckoutException(tx.buyingUnavailable);
    }
    if (_active != null) throw CheckoutException(tx.paymentNotCompleted);

    final done = Completer<PlayOutcome>();
    // Errors can land before anyone awaits the future.
    done.future.ignore();
    _active = (productId: productId, done: done);
    try {
      await _start();
      final found = await _iap.queryProductDetails({productId});
      final product = found.productDetails.firstOrNull;
      if (product == null) throw CheckoutException(tx.buyingUnavailable);

      final opened = await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(
          productDetails: product,
          // Checked by the server: a purchase unlocks only the account that
          // made it. A hash, so Google never receives the account id.
          applicationUserName: sha256.convert(utf8.encode(user)).toString(),
        ),
      );
      // Play also declines to open when the course is already owned.
      if (!opened) unawaited(_unlockOwned());
      return await done.future;
    } on CheckoutException {
      rethrow;
    } catch (e) {
      debugPrint('Play Billing: $e');
      throw CheckoutException(tx.buyingUnavailable);
    } finally {
      _active = null;
    }
  }

  static void _fail(String message) {
    final done = _active?.done;
    if (done != null && !done.isCompleted) {
      done.completeError(CheckoutException(message));
    }
  }

  static Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      final mine = p.productID == _active?.productId;
      switch (p.status) {
        case PurchaseStatus.pending:
          if (mine) _fail(tx.paymentPending);
        case PurchaseStatus.canceled:
          // Play does not say which product was cancelled or failed.
          _fail(tx.paymentCancelled);
        case PurchaseStatus.error:
          if ('${p.error?.message}'.contains('itemAlreadyOwned')) {
            unawaited(_unlockOwned());
          } else {
            _fail(tx.paymentFailedNothingCharged);
          }
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _confirm(p, mine: mine);
      }
    }
  }

  /// Bought earlier but never unlocked here: ask Play for it again.
  static Future<void> _unlockOwned() async {
    final done = _active?.done;
    try {
      await _iap.restorePurchases();
      await done?.future.timeout(const Duration(seconds: 15));
    } catch (_) {
      if (done != null && !done.isCompleted) {
        done.completeError(CheckoutException(tx.paymentNotCompleted));
      }
    }
  }

  /// Has the server check the purchase with Google and enrol the student.
  /// Only then is it acknowledged; Google refunds it after three days if
  /// that never happens, and delivers it again on the next [sync] until then.
  static Future<void> _confirm(PurchaseDetails p, {required bool mine}) async {
    final token = p.verificationData.serverVerificationData;
    if (token.isEmpty || Api.currentUserId == null) return;
    try {
      await Repo.confirmPlayPurchase(productId: p.productID, token: token);
    } catch (e) {
      debugPrint('Play purchase not confirmed: $e');
      if (mine) {
        _fail(e is CheckoutException ? e.message : tx.paymentPending);
      }
      return;
    }
    final done = _active?.done;
    if (mine && done != null && !done.isCompleted) {
      done.complete(const PaidWithPlay());
    }
    if (p.pendingCompletePurchase) {
      try {
        await _iap.completePurchase(p);
      } catch (e) {
        debugPrint('Play purchase not acknowledged: $e');
      }
    }
  }
}
