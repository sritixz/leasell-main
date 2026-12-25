import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../data/api_config.dart';
import '../../../data/billing_api_service.dart';
import '../../../data/secure_storage_service.dart';
import '../../../utils/app_colors.dart';

// Web-only import — only used when kIsWeb is true
import '../../../utils/razorpay_web.dart'
    if (dart.library.io) '../../../utils/razorpay_stub.dart';

// Mobile-only — only imported on non-web
import 'package:razorpay_flutter/razorpay_flutter.dart'
    if (dart.library.html) '../../../utils/razorpay_mobile_stub.dart';

class PricingScreen extends ConsumerStatefulWidget {
  const PricingScreen({super.key});

  @override
  ConsumerState<PricingScreen> createState() => _PricingScreenState();
}

class _PricingScreenState extends ConsumerState<PricingScreen> {
  final _storage = SecureStorageService();

  // Mobile only
  Razorpay? _razorpay;

  List<PlanModel> _plans = [];
  SubscriptionModel? _currentSub;
  bool _loading = true;
  String? _processingPlanId;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _razorpay = Razorpay();
      _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess);
      _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError);
      _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
    }
    _loadData();
  }

  @override
  void dispose() {
    _razorpay?.clear();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final token = await _storage.readToken();
      final results = await Future.wait([
        BillingApiService.getPlans(),
        if (token != null) BillingApiService.getSubscription(token),
      ]);
      setState(() {
        _plans = results[0] as List<PlanModel>;
        if (token != null && results.length > 1) {
          _currentSub = results[1] as SubscriptionModel;
        }
      });
    } catch (e) {
      _showSnack('Failed to load plans: $e', isError: true);
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _selectPlan(PlanModel plan) async {
    if (plan.price == 0) {
      _showSnack('You are already on the Free plan.');
      return;
    }
    if (_currentSub?.plan == plan.id) {
      _showSnack('You are already subscribed to ${plan.name}.');
      return;
    }

    setState(() => _processingPlanId = plan.id);
    try {
      final token = await _storage.readToken();
      if (token == null) throw const BillingApiException('Not authenticated');

      final order = await BillingApiService.createOrder(token, plan.id);
      final orderId = order['orderId'] as String;
      final amount = (order['amount'] as num).toInt();
      final currency = order['currency'] as String? ?? 'INR';

      if (kIsWeb) {
        // ── Web: use JS interop ──────────────────────────────────────────
        openRazorpayWeb(
          keyId: kRazorpayKeyId,
          amount: amount,
          currency: currency,
          orderId: orderId,
          name: 'Realtek',
          description: '${plan.name} — Monthly Subscription',
          themeColor: '#155DFC',
          onSuccess: (paymentId, oid, signature) async {
            await _verifyAndActivate(
              token: token,
              paymentId: paymentId,
              orderId: oid,
              signature: signature,
              planId: plan.id,
            );
          },
          onError: (msg) {
            setState(() => _processingPlanId = null);
            _showSnack(msg, isError: true);
          },
        );
      } else {
        // ── Mobile: use razorpay_flutter ─────────────────────────────────
        _razorpay!.open({
          'key': kRazorpayKeyId,
          'amount': amount,
          'currency': currency,
          'order_id': orderId,
          'name': 'Realtek',
          'description': '${plan.name} — Monthly Subscription',
          'prefill': {},
          'theme': {'color': '#155DFC'},
        });
      }
    } catch (e) {
      _showSnack('$e', isError: true);
      setState(() => _processingPlanId = null);
    }
  }

  Future<void> _verifyAndActivate({
    required String token,
    required String paymentId,
    required String orderId,
    required String signature,
    required String planId,
  }) async {
    try {
      final sub = await BillingApiService.verifyPayment(token, {
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
        'planId': planId,
      });
      setState(() {
        _currentSub = sub;
        _processingPlanId = null;
      });
      if (mounted) _showSuccessDialog();
    } catch (e) {
      setState(() => _processingPlanId = null);
      _showSnack('Payment received but verification failed: $e', isError: true);
    }
  }

  // Mobile callbacks
  void _onPaymentSuccess(PaymentSuccessResponse response) async {
    final token = await _storage.readToken();
    if (token == null) return;
    await _verifyAndActivate(
      token: token,
      paymentId: response.paymentId ?? '',
      orderId: response.orderId ?? '',
      signature: response.signature ?? '',
      planId: _processingPlanId ?? '',
    );
  }

  void _onPaymentError(PaymentFailureResponse response) {
    setState(() => _processingPlanId = null);
    _showSnack('Payment failed: ${response.message}', isError: true);
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    setState(() => _processingPlanId = null);
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
    ));
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 64),
            const SizedBox(height: 16),
            Text(
              'Subscription Activated!',
              style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Welcome to Premium. Enjoy your upgraded features.',
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.darkSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: Text('Done',
                style: GoogleFonts.inter(
                    color: AppColors.secondaryBlue, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.dark, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Choose a Plan',
          style: GoogleFonts.inter(
              fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.dark),
        ),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Unlock Premium Features',
                    style: GoogleFonts.inter(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.dark),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Get more visibility, leads, and AI-powered matching.',
                    style: GoogleFonts.inter(
                        fontSize: 14, color: AppColors.darkSecondary),
                  ),
                  const SizedBox(height: 24),
                  ..._plans.map((plan) => _PlanCard(
                        plan: plan,
                        isCurrentPlan: _currentSub?.plan == plan.id ||
                            (plan.id == 'free' && _currentSub == null),
                        isProcessing: _processingPlanId == plan.id,
                        onSelect: () => _selectPlan(plan),
                      )),
                  const SizedBox(height: 24),
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_outline, size: 14, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text('Secured by Razorpay',
                            style: GoogleFonts.inter(
                                fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Plan Card widget
// ─────────────────────────────────────────────────────────────────────────────

class _PlanCard extends StatelessWidget {
  final PlanModel plan;
  final bool isCurrentPlan;
  final bool isProcessing;
  final VoidCallback onSelect;

  const _PlanCard({
    required this.plan,
    required this.isCurrentPlan,
    required this.isProcessing,
    required this.onSelect,
  });

  Color get _planColor {
    switch (plan.id) {
      case 'premium_999':
        return const Color(0xFF6366F1);
      case 'premium_1999':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF64748B);
    }
  }

  bool get _isPaid => plan.price > 0;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCurrentPlan ? _planColor : Colors.grey.shade200,
          width: isCurrentPlan ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: _planColor.withOpacity(0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(plan.name,
                          style: GoogleFonts.inter(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: _planColor)),
                      const SizedBox(height: 2),
                      Text(
                        _isPaid ? '₹${plan.price}/month' : 'Free forever',
                        style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.dark),
                      ),
                    ],
                  ),
                ),
                if (isCurrentPlan)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: _planColor,
                        borderRadius: BorderRadius.circular(20)),
                    child: Text('Current',
                        style: GoogleFonts.inter(
                            fontSize: 11,
                            color: Colors.white,
                            fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...plan.features.map(
                  (f) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_rounded,
                            size: 16, color: _planColor),
                        const SizedBox(width: 8),
                        Text(f,
                            style: GoogleFonts.inter(
                                fontSize: 13, color: AppColors.dark)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (!isCurrentPlan && _isPaid)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isProcessing ? null : onSelect,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _planColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: isProcessing
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : Text('Get ${plan.name}',
                              style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w600, fontSize: 14)),
                    ),
                  ),
                if (isCurrentPlan && _isPaid)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: null,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: _planColor),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text('Active Plan',
                          style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: _planColor)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
