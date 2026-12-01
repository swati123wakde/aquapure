/// Build-time configuration. Pass with:
///   flutter run --dart-define-from-file=tool/dart_defines.json
class AppConfig {
  /// Deployed admin panel on Vercel (hosts /api/razorpay-order, /api/notify, …).
  static const apiUrl = String.fromEnvironment('API_URL');

  /// Razorpay TEST key id (rzp_test_…). The secret stays on Vercel.
  static const razorpayKeyId = String.fromEnvironment('RAZORPAY_KEY_ID');

  static const storeName = 'AquaPure';
  static const supportPhone = '+91 98765 43210';
  static const freeShippingAbove = 999;
  static const shippingFee = 99;

  static bool get onlinePaymentsEnabled => apiUrl.isNotEmpty && razorpayKeyId.isNotEmpty;
}
