// Stub for non-web platforms — openRazorpayWeb is never called on mobile
// but needs to exist for the conditional import to compile.
void openRazorpayWeb({
  required String keyId,
  required int amount,
  required String currency,
  required String orderId,
  required String name,
  required String description,
  required String themeColor,
  required void Function(String, String, String) onSuccess,
  required void Function(String) onError,
}) {
  throw UnsupportedError('openRazorpayWeb is only available on web');
}
