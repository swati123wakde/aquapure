import 'package:aquapure/models.dart';
import 'package:flutter_test/flutter_test.dart';

CartItem item(int price, int qty) =>
    CartItem(productId: 'p$price', name: 'Item', imageUrl: '', unitPrice: price, minQty: 1, stock: 99, qty: qty);

void main() {
  test('retail orders under ₹999 pay ₹99 delivery', () {
    final s = PriceSummary.of([item(249, 2)], dealer: false);
    expect(s.subtotal, 498);
    expect(s.shipping, 99);
    expect(s.total, 597);
  });

  test('free delivery from ₹999 and for dealers', () {
    expect(PriceSummary.of([item(999, 1)], dealer: false).shipping, 0);
    expect(PriceSummary.of([item(100, 1)], dealer: true).shipping, 0);
  });

  test('wallet never exceeds the amount due', () {
    final s = PriceSummary.of([item(50, 1)], dealer: false, wallet: 500, useWallet: true);
    expect(s.walletUsed, 149);
    expect(s.total, 0);
  });

  test('inr formats Indian grouping', () {
    expect(inr(1234567), '₹12,34,567');
  });
}
