// Web implementation using Razorpay JS checkout
// ignore_for_file: undefined_function, deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:js' as js;

void openRazorpayWeb({
  required String keyId,
  required int amount,
  required String currency,
  required String orderId,
  required String name,
  required String description,
  required String themeColor,
  required void Function(String paymentId, String orderId, String signature) onSuccess,
  required void Function(String message) onError,
}) {
  bool handled = false; // prevent double-firing onError after success

  final options = js.JsObject.jsify({
    'key': keyId,
    'amount': amount,
    'currency': currency,
    'order_id': orderId,
    'name': name,
    'description': description,
    'theme': {'color': themeColor},
    'handler': (js.JsObject response) {
      handled = true;
      final paymentId = response['razorpay_payment_id'] as String? ?? '';
      final oid = response['razorpay_order_id'] as String? ?? '';
      final signature = response['razorpay_signature'] as String? ?? '';
      onSuccess(paymentId, oid, signature);
    },
    'modal': {
      'ondismiss': () {
        if (!handled) {
          onError('Payment cancelled');
        }
      },
    },
  });

  final rzp = js.JsObject(js.context['Razorpay'] as js.JsFunction, [options]);

  // Listen for payment.failed event on the rzp instance
  rzp.callMethod('on', [
    'payment.failed',
    (js.JsObject failureResponse) {
      handled = true;
      final error = failureResponse['error'];
      String msg = 'Payment failed';
      if (error is js.JsObject) {
        msg = error['description'] as String? ??
            error['reason'] as String? ??
            'Payment failed';
      }
      onError(msg);
    },
  ]);

  rzp.callMethod('open');
}
