// Stub for web platform — razorpay_flutter types are never used on web
// but need to exist for the conditional import to compile.

class Razorpay {
  static const String EVENT_PAYMENT_SUCCESS = 'payment.success';
  static const String EVENT_PAYMENT_ERROR = 'payment.error';
  static const String EVENT_EXTERNAL_WALLET = 'payment.external_wallet';
  void on(String event, dynamic handler) {}
  void open(Map<String, dynamic> options) {}
  void clear() {}
}

class PaymentSuccessResponse {
  final String? paymentId;
  final String? orderId;
  final String? signature;
  const PaymentSuccessResponse({this.paymentId, this.orderId, this.signature});
}

class PaymentFailureResponse {
  final int? code;
  final String? message;
  const PaymentFailureResponse({this.code, this.message});
}

class ExternalWalletResponse {
  final String? walletName;
  const ExternalWalletResponse({this.walletName});
}
