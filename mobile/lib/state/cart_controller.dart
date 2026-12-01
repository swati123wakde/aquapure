import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

/// Cart persisted per user. Prices are taken from the product + role at add-time, so dealers
/// automatically get wholesale prices and minimum order quantities.
class CartController extends ChangeNotifier {
  String? _uid;
  bool _dealer = false;
  List<CartItem> items = [];

  int get count => items.fold(0, (s, i) => s + i.qty);
  bool get isEmpty => items.isEmpty;

  /// Called whenever the signed-in user / role changes.
  Future<void> bind(String? uid, bool dealer) async {
    if (uid == _uid && dealer == _dealer) return;
    final roleChanged = uid == _uid && dealer != _dealer;
    _uid = uid;
    _dealer = dealer;
    // bind() is called from a ProxyProvider during build — defer notifications to after the frame.
    await Future<void>.delayed(Duration.zero);
    if (uid == null) {
      items = [];
    } else if (roleChanged) {
      items = []; // pricing model changed (e.g. dealer just approved) — start fresh
      await _save();
    } else {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('cart_$uid');
      items = raw == null ? [] : (jsonDecode(raw) as List).map((e) => CartItem.fromJson(Map<String, dynamic>.from(e))).toList();
    }
    notifyListeners();
  }

  Future<void> _save() async {
    if (_uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cart_$_uid', jsonEncode(items.map((e) => e.toJson()).toList()));
  }

  void add(Product p, {int? qty}) {
    final min = p.minQty(_dealer);
    final q = (qty ?? min) < min ? min : (qty ?? min);
    final i = items.indexWhere((e) => e.productId == p.id);
    if (i >= 0) {
      items[i].qty += q;
    } else {
      items.add(
        CartItem(
          productId: p.id,
          name: p.name,
          imageUrl: p.imageUrl,
          unitPrice: p.unitPrice(_dealer),
          minQty: min,
          stock: p.stock,
          qty: q,
        ),
      );
    }
    notifyListeners();
    _save();
  }

  void setQty(String productId, int qty) {
    final i = items.indexWhere((e) => e.productId == productId);
    if (i < 0) return;
    items[i].qty = qty < items[i].minQty ? items[i].minQty : qty;
    notifyListeners();
    _save();
  }

  void remove(String productId) {
    items.removeWhere((e) => e.productId == productId);
    notifyListeners();
    _save();
  }

  void clear() {
    items = [];
    notifyListeners();
    _save();
  }
}
