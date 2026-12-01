import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../config.dart';
import '../models.dart';
import '../services/api.dart';
import '../services/order_service.dart';
import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'address_picker_screen.dart';
import 'order_success_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _razorpay = Razorpay();
  String? _addressId;
  String _method = AppConfig.onlinePaymentsEnabled ? 'razorpay' : 'cod';
  bool _useWallet = false, _busy = false;
  PriceSummary? _serverSummary; // amount confirmed by /api/razorpay-order

  @override
  void initState() {
    super.initState();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaid);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPayError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse r) => _snack('Opening ${r.walletName}…'));
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Map<String, dynamic>? _address(AuthController auth) {
    final list = auth.addresses;
    if (list.isEmpty) return null;
    return list.firstWhere((a) => a['id'] == _addressId, orElse: () => list.last);
  }

  Future<void> _place() async {
    final auth = context.read<AuthController>();
    final cart = context.read<CartController>();
    final address = _address(auth);
    if (address == null) return _snack('Please add a delivery address.');
    for (final i in cart.items) {
      if (i.qty < i.minQty) return _snack('${i.name} needs at least ${i.minQty} units.');
    }
    final sum = PriceSummary.of(cart.items, dealer: auth.isDealer, wallet: auth.wallet, useWallet: _useWallet);
    setState(() => _busy = true);
    try {
      if (_method == 'cod' || sum.total == 0) {
        await _finish(sum, {'method': sum.total == 0 ? 'wallet' : 'cod', 'status': sum.total == 0 ? 'paid' : 'pending'});
        return;
      }
      // Server computes the amount from Firestore prices, so it can't be tampered with on the device.
      final rp = await Api.post('/api/razorpay-order', {
        'items': cart.items.map((i) => {'productId': i.productId, 'qty': i.qty}).toList(),
        'useWallet': _useWallet,
      });
      _serverSummary = PriceSummary.fromJson(Map<String, dynamic>.from(rp['summary']));
      final p = auth.profile!;
      _razorpay.open({
        'key': rp['keyId'] ?? AppConfig.razorpayKeyId,
        'order_id': rp['orderId'],
        'amount': rp['amount'],
        'currency': 'INR',
        'name': 'AquaPure',
        'description': '${cart.items.length} item(s)',
        'prefill': {'name': p['name'], 'email': p['email'], 'contact': p['phone']},
        'theme': {'color': auth.isDealer ? '#FF7043' : '#FFB300'},
      });
    } catch (e) {
      _snack('Could not place order: $e');
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onPaid(PaymentSuccessResponse r) async {
    try {
      await Api.post('/api/razorpay-verify', {
        'razorpay_order_id': r.orderId,
        'razorpay_payment_id': r.paymentId,
        'razorpay_signature': r.signature,
      });
      await _finish(_serverSummary!, {
        'method': 'razorpay',
        'status': 'paid',
        'razorpayOrderId': r.orderId,
        'razorpayPaymentId': r.paymentId,
      });
    } catch (e) {
      _snack('Payment verification failed: $e (Payment ID ${r.paymentId})');
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onPayError(PaymentFailureResponse r) {
    _snack(r.code == Razorpay.PAYMENT_CANCELLED ? 'Payment cancelled' : 'Payment failed: ${r.message ?? 'unknown error'}');
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _finish(PriceSummary sum, Map<String, dynamic> payment) async {
    final auth = context.read<AuthController>();
    final cart = context.read<CartController>();
    final nav = Navigator.of(context);
    final orderId = await createOrder(auth: auth, items: cart.items, summary: sum, address: _address(auth)!, payment: payment);
    cart.clear();
    Api.notify('order_placed', orderId); // push + email + SMS via Vercel
    nav.popUntil((r) => r.isFirst);
    nav.push(
      MaterialPageRoute(
        builder: (_) => OrderSuccessScreen(orderId: orderId, total: sum.total),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final cart = context.watch<CartController>();
    final dealer = auth.isDealer;
    final addresses = auth.addresses;
    final selected = _address(auth);
    final sum = PriceSummary.of(cart.items, dealer: dealer, wallet: auth.wallet, useWallet: _useWallet);

    Widget methodTile(String key, IconData icon, String title, String sub, {bool enabled = true}) {
      final on = _method == key;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: enabled ? () => setState(() => _method = key) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: on ? context.colors.primary.withValues(alpha: 0.12) : context.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: on ? context.colors.primary : context.colors.outline, width: on ? 1.6 : 1),
            ),
            child: Opacity(
              opacity: enabled ? 1 : 0.45,
              child: Row(
                children: [
                  Icon(icon, color: context.accentText),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(sub, style: TextStyle(color: context.muted, fontSize: 12)),
                      ],
                    ),
                  ),
                  Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, color: context.accentText),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SectionTitle(
            'Deliver to',
            trailing: TextButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressPickerScreen())),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Add on map'),
            ),
          ),
          if (addresses.isEmpty)
            Panel(
              child: Text(
                'No saved addresses yet. Tap “Add on map” to pin your location.',
                style: TextStyle(color: context.muted),
              ),
            )
          else
            ...addresses.reversed.map((a) {
              final on = selected?['id'] == a['id'];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => setState(() => _addressId = a['id']),
                  child: Panel(
                    borderColor: on ? context.colors.primary : null,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(a['label'] == 'Work' ? Icons.work_outline : Icons.home_outlined, color: context.accentText),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${a['label']} · ${a['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(
                                '${a['line1']}${(a['line2'] ?? '').isNotEmpty ? ', ${a['line2']}' : ''}, ${a['city']} ${a['pincode']}',
                                style: TextStyle(color: context.muted, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        if (on) Icon(Icons.check_circle, color: context.accentText),
                      ],
                    ),
                  ),
                ),
              );
            }),
          const SectionTitle('Payment'),
          methodTile(
            'razorpay',
            Icons.credit_card_rounded,
            'Pay online (Razorpay)',
            AppConfig.onlinePaymentsEnabled ? 'UPI, cards, netbanking · test mode' : 'Set API_URL & RAZORPAY_KEY_ID to enable',
            enabled: AppConfig.onlinePaymentsEnabled,
          ),
          methodTile(
            'cod',
            Icons.payments_outlined,
            dealer ? 'Pay on delivery / credit' : 'Cash on delivery',
            'Pay when your order arrives',
          ),
          if (auth.wallet > 0)
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.account_balance_wallet_outlined, color: AppColors.success),
                title: Text('Use wallet credit (${inr(auth.wallet)})'),
                value: _useWallet,
                onChanged: (v) => setState(() => _useWallet = v),
              ),
            ),
          const SectionTitle('Order summary'),
          Panel(
            child: Column(
              children: [
                ...cart.items.map((i) => SummaryRow('${i.name.replaceFirst('AquaPure ', '')} × ${i.qty}', inr(i.lineTotal))),
                const Divider(height: 18),
                SummaryRow('Subtotal', inr(sum.subtotal)),
                SummaryRow('Delivery', sum.shipping > 0 ? inr(sum.shipping) : 'FREE'),
                if (sum.walletUsed > 0) SummaryRow('Wallet', '- ${inr(sum.walletUsed)}', color: AppColors.success),
                SummaryRow('To pay', inr(sum.total), bold: true),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: dealer ? FilledButton.styleFrom(backgroundColor: AppColors.dealer, foregroundColor: Colors.white) : null,
            onPressed: _busy || cart.isEmpty ? null : _place,
            icon: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Icon(Icons.lock_rounded),
            label: Text(_method == 'razorpay' && sum.total > 0 ? 'Pay ${inr(sum.total)}' : 'Place order · ${inr(sum.total)}'),
          ),
        ),
      ),
    );
  }
}
