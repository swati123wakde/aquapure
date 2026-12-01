import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/api.dart';
import '../services/order_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class OrderDetailScreen extends StatelessWidget {
  final String orderId;
  const OrderDetailScreen({super.key, required this.orderId});

  Future<void> _cancel(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cancel order?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep order')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Cancel order', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await cancelOrder(orderId);
      Api.notify('order_status', orderId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Order details')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('orders').doc(orderId).snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final o = snap.data!.data();
          if (o == null) return const EmptyState(icon: Icons.error_outline, title: 'Order not found');
          final status = o['status'] as String? ?? 'placed';
          final current = orderSteps.indexOf(status);
          final history = List<Map<String, dynamic>>.from(
            (o['statusHistory'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)),
          );
          dynamic when(String s) => history.where((h) => h['status'] == s).map((h) => h['at']).firstOrNull;
          final items = List<Map<String, dynamic>>.from((o['items'] as List).map((e) => Map<String, dynamic>.from(e)));
          final a = Map<String, dynamic>.from(o['address'] ?? {});
          final pay = Map<String, dynamic>.from(o['payment'] ?? {});

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              Panel(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Order ${shortId(orderId)}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                          Text('Placed ${fmtDate(o['createdAt'])}', style: TextStyle(color: context.muted)),
                        ],
                      ),
                    ),
                    StatusBadge(status),
                  ],
                ),
              ),
              const SectionTitle('Tracking'),
              Panel(
                child: status == 'cancelled'
                    ? const Text(
                        'This order was cancelled.',
                        style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < orderSteps.length; i++)
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Column(
                                    children: [
                                      AnimatedContainer(
                                        duration: const Duration(milliseconds: 400),
                                        width: 26,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: i <= current ? AppColors.amber : context.colors.outline,
                                        ),
                                        child: i <= current ? const Icon(Icons.check, size: 16, color: Colors.black) : null,
                                      ),
                                      if (i < orderSteps.length - 1)
                                        Expanded(
                                          child: Container(
                                            width: 2,
                                            color: i < current ? AppColors.amber : context.colors.outline,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 12),
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 18, top: 2),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          statusLabels[orderSteps[i]]!,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: i <= current ? null : context.muted,
                                          ),
                                        ),
                                        if (when(orderSteps[i]) != null)
                                          Text(
                                            fmtDate(when(orderSteps[i])),
                                            style: TextStyle(color: context.muted, fontSize: 12),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
              const SectionTitle('Items'),
              Panel(
                child: Column(
                  children: [
                    for (final it in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            NetImage(it['imageUrl'] ?? '', width: 50, height: 50, radius: 10, padding: const EdgeInsets.all(3)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    it['name'],
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    '${it['qty']} × ${inr(it['unitPrice'])}',
                                    style: TextStyle(color: context.muted, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            Text(inr(it['lineTotal']), style: const TextStyle(fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    const Divider(height: 16),
                    SummaryRow('Subtotal', inr(o['subtotal'])),
                    SummaryRow('Delivery', (o['shipping'] ?? 0) > 0 ? inr(o['shipping']) : 'FREE'),
                    if ((o['walletUsed'] ?? 0) > 0) SummaryRow('Wallet', '- ${inr(o['walletUsed'])}', color: AppColors.success),
                    SummaryRow('Total', inr(o['total']), bold: true),
                  ],
                ),
              ),
              const SectionTitle('Delivery & payment'),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${a['name']} · ${a['phone']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      '${a['line1']}${(a['line2'] ?? '').isNotEmpty ? ', ${a['line2']}' : ''}, ${a['city']}, ${a['state']} ${a['pincode']}',
                      style: TextStyle(color: context.muted),
                    ),
                    const SizedBox(height: 10),
                    SummaryRow('Payment', switch (pay['method']) {
                      'razorpay' => 'Razorpay (online)',
                      'cod' => 'Cash on delivery',
                      _ => 'Wallet',
                    }),
                    SummaryRow(
                      'Status',
                      pay['status'] == 'paid' ? 'Paid' : 'Pay on delivery',
                      color: pay['status'] == 'paid' ? AppColors.success : AppColors.warning,
                    ),
                    if (pay['razorpayPaymentId'] != null) SummaryRow('Payment ID', pay['razorpayPaymentId']),
                  ],
                ),
              ),
              if (status == 'placed') ...[
                const SizedBox(height: 20),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                  onPressed: () => _cancel(context),
                  child: const Text('Cancel order'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
