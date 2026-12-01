import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models.dart';
import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart';
import 'main_shell.dart';
import 'product_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final dealer = context.watch<AuthController>().isDealer;
    final sum = PriceSummary.of(cart.items, dealer: dealer);

    return Scaffold(
      appBar: AppBar(title: Text(dealer ? 'Bulk order' : 'Cart')),
      body: cart.isEmpty
          ? EmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Your cart is empty',
              subtitle: 'Browse purifiers, filters and spares to get started.',
              action: SizedBox(
                width: 220,
                child: FilledButton(onPressed: () => MainShell.goTo(context, 0), child: const Text('Start shopping')),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [
                if (dealer)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.dealer.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.storefront_outlined, color: AppColors.dealer, size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Bulk order · wholesale prices · free shipping',
                            style: TextStyle(color: AppColors.dealer, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                for (final (i, item) in cart.items.indexed)
                  FadeSlideIn(
                    index: i,
                    child: Dismissible(
                      key: ValueKey(item.productId),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) => cart.remove(item.productId),
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(18)),
                        child: const Icon(Icons.delete_outline, color: Colors.white),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Panel(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => ProductScreen(productId: item.productId)),
                                ),
                                child: NetImage(item.imageUrl, width: 76, height: 76),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${inr(item.unitPrice)} each${dealer ? ' · MOQ ${item.minQty}' : ''}',
                                      style: TextStyle(color: context.muted, fontSize: 12),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        QtyStepper(
                                          value: item.qty,
                                          min: item.minQty,
                                          max: item.stock < 1 ? 999 : item.stock,
                                          onChanged: (q) => cart.setQty(item.productId, q),
                                        ),
                                        const Spacer(),
                                        Text(inr(item.lineTotal), style: const TextStyle(fontWeight: FontWeight.w900)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Text(
                  'Swipe left to remove an item',
                  style: TextStyle(color: context.muted, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                border: Border(top: BorderSide(color: context.colors.outline)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SummaryRow('Subtotal', inr(sum.subtotal)),
                  SummaryRow(
                    'Delivery',
                    sum.shipping > 0 ? inr(sum.shipping) : 'FREE',
                    color: sum.shipping > 0 ? null : AppColors.success,
                  ),
                  if (!dealer && sum.shipping > 0)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Add ${inr(AppConfig.freeShippingAbove - sum.subtotal)} more for free delivery',
                        style: TextStyle(color: context.accentText, fontSize: 12),
                      ),
                    ),
                  SummaryRow('Total', inr(sum.total), bold: true),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    style: dealer
                        ? FilledButton.styleFrom(backgroundColor: AppColors.dealer, foregroundColor: Colors.white)
                        : null,
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutScreen())),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(dealer ? 'Place bulk order' : 'Proceed to checkout'),
                  ),
                ],
              ),
            ),
    );
  }
}
