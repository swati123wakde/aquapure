import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'order_detail_screen.dart';

class OrderSuccessScreen extends StatelessWidget {
  final String orderId;
  final int total;
  const OrderSuccessScreen({super.key, required this.orderId, required this.total});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  width: 124,
                  height: 124,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: [Color(0xFFFFC107), Color(0xFFFF8F00)]),
                    boxShadow: [BoxShadow(color: AppColors.amber.withValues(alpha: 0.45), blurRadius: 40)],
                  ),
                  child: const Icon(Icons.check_rounded, size: 70, color: Colors.black),
                ),
              ),
              const SizedBox(height: 28),
              FadeSlideIn(
                index: 4,
                child: Column(
                  children: [
                    const Text('Order placed!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    Text(
                      'Order ${shortId(orderId)} · ${inr(total)}\nWe\'ve sent a confirmation by push, email & SMS.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.muted, height: 1.5),
                    ),
                    const SizedBox(height: 30),
                    FilledButton.icon(
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: orderId)),
                      ),
                      icon: const Icon(Icons.local_shipping_outlined),
                      label: const Text('Track order'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Continue shopping')),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
