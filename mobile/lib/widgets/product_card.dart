import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'common.dart';

class ProductCard extends StatelessWidget {
  final Product product;
  final bool dealer;
  final int index;
  final VoidCallback onTap, onAdd;
  const ProductCard({
    super.key,
    required this.product,
    required this.dealer,
    required this.index,
    required this.onTap,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final p = product;
    return FadeSlideIn(
      index: index,
      child: Material(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.colors.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Hero(
                          tag: 'img-${p.id}',
                          child: NetImage(p.imageUrl, radius: 0, padding: const EdgeInsets.all(10)),
                        ),
                      ),
                      if (dealer)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: AppColors.dealer, borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              '-${p.dealerSavingPct}% wholesale',
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.category,
                        style: TextStyle(color: context.muted, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        height: 36,
                        child: Text(
                          p.shortName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.25),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 15, color: AppColors.amber),
                          Text(' ${p.rating}', style: TextStyle(color: context.muted, fontSize: 12)),
                          if (dealer) Text('  ·  MOQ ${p.minDealerQty}', style: TextStyle(color: context.muted, fontSize: 11)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  inr(p.unitPrice(dealer)),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: dealer ? AppColors.dealer : null,
                                  ),
                                ),
                                if (dealer)
                                  Text(
                                    inr(p.price),
                                    style: TextStyle(fontSize: 11, color: context.muted, decoration: TextDecoration.lineThrough),
                                  ),
                              ],
                            ),
                          ),
                          Material(
                            color: dealer ? AppColors.dealer : context.colors.primary,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              onTap: onAdd,
                              borderRadius: BorderRadius.circular(10),
                              child: const SizedBox(width: 36, height: 36, child: Icon(Icons.add, color: Colors.black)),
                            ),
                          ),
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
    );
  }
}
