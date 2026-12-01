import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/push.dart';
import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../state/products_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ProductScreen extends StatefulWidget {
  final String productId;
  const ProductScreen({super.key, required this.productId});
  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  int? _qty;

  void _openZoom(Product p) => Navigator.push(
    context,
    PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, __, ___) => _ZoomView(product: p),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProductsController>().byId(widget.productId);
    final dealer = context.watch<AuthController>().isDealer;
    if (p == null)
      return const Scaffold(
        body: EmptyState(icon: Icons.error_outline, title: 'Product not found'),
      );
    final qty = _qty ?? p.minQty(dealer);
    final price = p.unitPrice(dealer);
    final related = context
        .read<ProductsController>()
        .products
        .where((x) => x.category == p.category && x.id != p.id)
        .take(6)
        .toList();

    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          GestureDetector(
            onTap: () => _openZoom(p),
            child: Stack(
              children: [
                Hero(
                  tag: 'img-${p.id}',
                  child: NetImage(p.imageUrl, height: 340, width: double.infinity, radius: 0, padding: const EdgeInsets.all(18)),
                ),
                Positioned(
                  right: 14,
                  bottom: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.zoom_in_rounded, size: 16, color: AppColors.amber),
                        SizedBox(width: 4),
                        Text('Tap to zoom', style: TextStyle(color: Colors.white, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.category,
                    style: TextStyle(color: context.accentText, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(p.name, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, size: 18, color: AppColors.amber),
                          Text(' ${p.rating}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                      Text(
                        p.warrantyMonths > 0 ? '${p.warrantyMonths}-month warranty' : 'No warranty',
                        style: TextStyle(color: context.muted),
                      ),
                      Text(
                        p.stock > 0 ? 'In stock' : 'Out of stock',
                        style: TextStyle(color: p.stock > 0 ? AppColors.success : AppColors.danger, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Panel(
                    color: dealer ? AppColors.dealer.withValues(alpha: 0.10) : null,
                    borderColor: dealer ? AppColors.dealer.withValues(alpha: 0.4) : null,
                    child: dealer
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Wholesale price',
                                style: TextStyle(color: AppColors.dealer, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    inr(price),
                                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.dealer),
                                  ),
                                  Text('  / unit', style: TextStyle(color: context.muted)),
                                  const Spacer(),
                                  Text(
                                    'MRP ${inr(p.price)}',
                                    style: TextStyle(color: context.muted, decoration: TextDecoration.lineThrough),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text('Minimum order quantity: ${p.minDealerQty} units', style: TextStyle(color: context.muted)),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(inr(price), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                              Text(
                                'Inclusive of all taxes${p.category == 'RO Purifiers' ? ' · Free installation' : ''}',
                                style: TextStyle(color: context.muted),
                              ),
                            ],
                          ),
                  ),
                  const SectionTitle('About this product'),
                  Text(p.description, style: TextStyle(color: context.muted, height: 1.5)),
                  const SectionTitle('Key features'),
                  ...p.features.map(
                    (f) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 20, color: AppColors.amber),
                          const SizedBox(width: 10),
                          Expanded(child: Text(f)),
                        ],
                      ),
                    ),
                  ),
                  if (related.isNotEmpty) const SectionTitle('You may also need'),
                  if (related.isNotEmpty)
                    SizedBox(
                      height: 150,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: related.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => InkWell(
                          onTap: () =>
                              Navigator.push(context, MaterialPageRoute(builder: (_) => ProductScreen(productId: related[i].id))),
                          child: SizedBox(
                            width: 112,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                NetImage(related[i].imageUrl, width: 112, height: 96),
                                const SizedBox(height: 6),
                                Text(
                                  related[i].shortName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: context.colors.surface,
            border: Border(top: BorderSide(color: context.colors.outline)),
          ),
          child: Row(
            children: [
              QtyStepper(
                value: qty,
                min: p.minQty(dealer),
                max: p.stock < 1 ? 1 : p.stock,
                onChanged: (v) => setState(() => _qty = v),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: FilledButton.icon(
                  style: dealer ? FilledButton.styleFrom(backgroundColor: AppColors.dealer, foregroundColor: Colors.white) : null,
                  onPressed: p.stock <= 0
                      ? null
                      : () {
                          context.read<CartController>().add(p, qty: qty);
                          Push.toast('Added to cart');
                        },
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: Text('Add · ${inr(price * qty)}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen pinch-to-zoom lightbox.
class _ZoomView extends StatelessWidget {
  final Product product;
  const _ZoomView({required this.product});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      title: Text(product.shortName, style: const TextStyle(color: Colors.black, fontSize: 16)),
    ),
    body: PhotoView(
      heroAttributes: PhotoViewHeroAttributes(tag: 'img-${product.id}'),
      imageProvider: NetworkImage(product.imageUrl),
      backgroundDecoration: const BoxDecoration(color: Colors.white),
      minScale: PhotoViewComputedScale.contained,
      maxScale: PhotoViewComputedScale.covered * 3,
    ),
  );
}
