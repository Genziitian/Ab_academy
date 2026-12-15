import '../../screens/purchase/billdesk_screen.dart';
import 'play_store.dart';
import 'repositories.dart';
import '../../l10n/strings.dart';

/// What the success screen shows after a purchase.
class PaymentReceipt {
  const PaymentReceipt({
    required this.courseId,
    required this.orderId,
    required this.amountInr,
    required this.method,
    required this.testMode,
  });

  final String courseId;
  
  /// Null for Google Play, whose own receipt carries the order number.
  final String? orderId;
  final int amountInr;
  final String method;

  /// True when nothing was charged (mock data).
  final bool testMode;
}

/// Sells a course. Google's sheet opens first; the student pays there with
/// Google Play, or picks BillDesk and pays on BillDesk's page. Either way the
/// server confirms the payment before the course unlocks.
class PaymentService {
  /// Throws [CheckoutException] with a message fit for the student when the
  /// payment did not complete; returns the receipt once the course is paid.
  Future<PaymentReceipt> buy({
    required String courseId,
    required int amountInr,
    required String? state,
    required Future<String?> Function(BillDeskPage page) openPaymentPage,
  }) async {
    final productId = await Repo.playProductId(courseId);
    if (productId == null) throw CheckoutException(tx.buyingUnavailable);

    final String token;
    switch (await PlayStore.buy(productId)) {
      case PaidWithPlay():
        return PaymentReceipt(
          courseId: courseId,
          orderId: null,
          amountInr: amountInr,
          method: 'Google Play',
          testMode: false,
        );
      case ChoseBillDesk(token: final t):
        token = t;
    }

    final page = BillDeskPage.fromJson(
      await Repo.billdesk({
        'action': 'create',
        'course_id': courseId,
        'external_transaction_token': token,
        'state': state,
      }),
    );
    final returned = await openPaymentPage(page);

    final Map<String, dynamic> status;
    try {
      status = await Repo.billdesk({
        'action': 'status',
        'order_id': page.orderId,
      });
    } catch (_) {
      // The student may have paid; never tell them nothing was charged.
      throw CheckoutException(tx.paymentPending);
    }
    switch (status['state']) {
      case 'paid':
        return PaymentReceipt(
          courseId: courseId,
          orderId: page.orderId,
          amountInr: page.amountInr,
          method: 'BillDesk',
          testMode: false,
        );
      case 'pending':
        throw CheckoutException(tx.paymentPending);
      case 'not_paid' when returned == null:
        throw CheckoutException(tx.paymentCancelled);
      default:
        throw CheckoutException(tx.paymentFailedNothingCharged);
    }
  }
}
