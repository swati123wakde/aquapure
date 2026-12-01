import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'config.dart';

final _inr = NumberFormat.decimalPattern('en_IN');
String inr(num? n) => '₹${_inr.format((n ?? 0).round())}';
String shortId(String id) => '#${id.length > 6 ? id.substring(id.length - 6).toUpperCase() : id.toUpperCase()}';

DateTime? toDate(dynamic v) => v is Timestamp
    ? v.toDate()
    : v is DateTime
    ? v
    : null;
String fmtDate(dynamic v, {bool time = true}) {
  final d = toDate(v);
  if (d == null) return '—';
  return DateFormat(time ? 'd MMM yyyy, h:mm a' : 'EEE, d MMM yyyy').format(d);
}

const orderSteps = ['placed', 'confirmed', 'shipped', 'delivered'];
const statusLabels = {
  'placed': 'Placed',
  'confirmed': 'Confirmed',
  'shipped': 'Shipped',
  'delivered': 'Delivered',
  'cancelled': 'Cancelled',
  'open': 'Open',
  'assigned': 'Technician assigned',
  'completed': 'Completed',
  'pending': 'Pending',
  'approved': 'Approved',
  'rejected': 'Rejected',
};

class Product {
  final String id, name, category, description, imageUrl;
  final int price, dealerPrice, minDealerQty, stock, warrantyMonths;
  final double rating;
  final List<String> features;

  Product({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.imageUrl,
    required this.price,
    required this.dealerPrice,
    required this.minDealerQty,
    required this.stock,
    required this.warrantyMonths,
    required this.rating,
    required this.features,
  });

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    int n(String k, [int def = 0]) => (d[k] as num?)?.toInt() ?? def;
    return Product(
      id: doc.id,
      name: d['name'] ?? '',
      category: d['category'] ?? '',
      description: d['description'] ?? '',
      imageUrl: d['imageUrl'] ?? '',
      price: n('price'),
      dealerPrice: n('dealerPrice'),
      minDealerQty: n('minDealerQty', 1),
      stock: n('stock'),
      warrantyMonths: n('warrantyMonths'),
      rating: (d['rating'] as num?)?.toDouble() ?? 4.5,
      features: List<String>.from(d['features'] ?? const []),
    );
  }

  String get shortName => name.replaceFirst('AquaPure ', '');
  int unitPrice(bool dealer) => dealer ? dealerPrice : price;
  int minQty(bool dealer) => dealer ? (minDealerQty < 1 ? 1 : minDealerQty) : 1;
  int get dealerSavingPct => price == 0 ? 0 : ((1 - dealerPrice / price) * 100).round();
}

class CartItem {
  final String productId, name, imageUrl;
  final int unitPrice, minQty, stock;
  int qty;
  CartItem({
    required this.productId,
    required this.name,
    required this.imageUrl,
    required this.unitPrice,
    required this.minQty,
    required this.stock,
    required this.qty,
  });

  int get lineTotal => unitPrice * qty;
  Map<String, dynamic> toJson() => {
    'productId': productId,
    'name': name,
    'imageUrl': imageUrl,
    'unitPrice': unitPrice,
    'minQty': minQty,
    'stock': stock,
    'qty': qty,
  };
  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
    productId: j['productId'],
    name: j['name'],
    imageUrl: j['imageUrl'] ?? '',
    unitPrice: j['unitPrice'],
    minQty: j['minQty'] ?? 1,
    stock: j['stock'] ?? 999,
    qty: j['qty'],
  );
}

class PriceSummary {
  final int subtotal, shipping, walletUsed, total;
  const PriceSummary(this.subtotal, this.shipping, this.walletUsed, this.total);

  /// Mirrors admin/api/_lib/pricing.js so the app shows exactly what Razorpay will charge.
  factory PriceSummary.of(List<CartItem> items, {required bool dealer, int wallet = 0, bool useWallet = false}) {
    final sub = items.fold<int>(0, (s, i) => s + i.lineTotal);
    final ship = dealer || sub == 0 || sub >= AppConfig.freeShippingAbove ? 0 : AppConfig.shippingFee;
    final used = useWallet ? (wallet < sub + ship ? wallet : sub + ship) : 0;
    return PriceSummary(sub, ship, used, sub + ship - used);
  }

  factory PriceSummary.fromJson(Map<String, dynamic> j) => PriceSummary(
    (j['subtotal'] as num).toInt(),
    (j['shipping'] as num).toInt(),
    (j['walletUsed'] as num).toInt(),
    (j['total'] as num).toInt(),
  );
}
