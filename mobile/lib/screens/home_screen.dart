import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/push.dart';
import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../state/products_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import 'product_screen.dart';

const categories = ['All', 'RO Purifiers', 'UV & UF Purifiers', 'Dispensers', 'Pumps', 'Filters', 'Spares'];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _cat = 'All';
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final pc = context.watch<ProductsController>();
    final dealer = auth.isDealer;
    final term = _q.trim().toLowerCase();
    final list = pc.products
        .where(
          (p) =>
              (_cat == 'All' || p.category == _cat) && (term.isEmpty || '${p.name} ${p.category}'.toLowerCase().contains(term)),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.water_drop_rounded, color: AppColors.amber),
            const SizedBox(width: 6),
            Text(dealer ? 'AquaPure Wholesale' : 'AquaPure'),
          ],
        ),
      ),
      body: pc.loading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  sliver: SliverList.list(
                    children: [
                      FadeSlideIn(
                        child: AmberBanner(
                          dealer: dealer,
                          eyebrow: 'Hi ${auth.name.split(' ').first} 👋',
                          title: dealer ? 'Wholesale pricing is active' : 'Free installation on every RO purifier',
                          subtitle: dealer
                              ? '${auth.profile?['businessName'] ?? ''} · bulk orders ship free'
                              : 'Free delivery above ₹999 · Book service anytime',
                          icon: dealer ? Icons.storefront_rounded : Icons.water_drop_rounded,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        onChanged: (v) => setState(() => _q = v),
                        decoration: const InputDecoration(
                          hintText: 'Search purifiers, filters, pumps…',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: categories.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, i) => ChoiceChip(
                            label: Text(categories[i]),
                            selected: _cat == categories[i],
                            showCheckmark: false,
                            labelStyle: TextStyle(
                              color: _cat == categories[i] ? Colors.black : null,
                              fontWeight: FontWeight.w700,
                            ),
                            onSelected: (_) => setState(() => _cat = categories[i]),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                        child: Text('${list.length} products', style: TextStyle(color: context.muted)),
                      ),
                    ],
                  ),
                ),
                if (list.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.search_off_rounded,
                      title: pc.error != null ? 'Could not load products' : 'No products found',
                      subtitle: pc.error ?? 'Try a different search or category.',
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    sliver: SliverGrid.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.56,
                      ),
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final p = list[i];
                        return ProductCard(
                          product: p,
                          dealer: dealer,
                          index: i,
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id))),
                          onAdd: () {
                            context.read<CartController>().add(p);
                            Push.toast('${p.shortName} added to cart');
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}
