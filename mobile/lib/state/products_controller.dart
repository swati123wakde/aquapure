import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models.dart';

/// Live product catalog — edits in the admin panel appear in the app instantly.
class ProductsController extends ChangeNotifier {
  List<Product> products = [];
  bool loading = true;
  String? error;
  StreamSubscription? _sub;

  ProductsController() {
    _sub = FirebaseFirestore.instance
        .collection('products')
        .where('active', isEqualTo: true)
        .snapshots()
        .listen(
          (snap) {
            products = snap.docs.map(Product.fromDoc).toList()..sort((a, b) => a.id.compareTo(b.id));
            loading = false;
            error = null;
            notifyListeners();
          },
          onError: (e) {
            loading = false;
            error = e.toString();
            notifyListeners();
          },
        );
  }

  Product? byId(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
