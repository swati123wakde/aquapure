import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return Scaffold(
      appBar: AppBar(title: Text(auth.isDealer ? 'Bulk orders' : 'My orders')),
      // Real-time: status changes made in the admin panel show up immediately.
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('orders').where('userId', isEqualTo: auth.uid).snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final orders = snap.data!.docs.map((d) => {'id': d.id, ...d.data()}).toList()
            ..sort((a, b) => (toDate(b['createdAt']) ?? DateTime.now()).compareTo(toDate(a['createdAt']) ?? DateTime.now()));
          if (orders.isEmpty) {
            return const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              subtitle: 'Your orders will appear here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: orders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final o = orders[i];
              final items = List<Map<String, dynamic>>.from((o['items'] as List).map((e) => Map<String, dynamic>.from(e)));
              final pay = Map<String, dynamic>.from(o['payment'] ?? {});
              return FadeSlideIn(
                index: i,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: o['id']))),
                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(
                                          text: shortId(o['id']),
                                          style: const TextStyle(fontWeight: FontWeight.w900),
                                        ),
                                        if (o['type'] == 'bulk')
                                          const TextSpan(
                                            text: '  BULK',
                                            style: TextStyle(color: AppColors.dealer, fontWeight: FontWeight.w800, fontSize: 12),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Text(fmtDate(o['createdAt']), style: TextStyle(color: context.muted, fontSize: 12)),
                                ],
                              ),
                            ),
                            StatusBadge(o['status'] ?? 'placed'),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            for (final it in items.take(4))
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: NetImage(
                                  it['imageUrl'] ?? '',
                                  width: 48,
                                  height: 48,
                                  radius: 10,
                                  padding: const EdgeInsets.all(3),
                                ),
                              ),
                            if (items.length > 4) Text('+${items.length - 4}', style: TextStyle(color: context.muted)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${o['itemCount']} item(s) · ${pay['method'] == 'razorpay' ? 'Paid online' : (pay['method'] ?? '').toString().toUpperCase()}',
                                style: TextStyle(color: context.muted),
                              ),
                            ),
                            Text(inr(o['total']), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
