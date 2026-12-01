import 'package:cloud_firestore/cloud_firestore.dart';

import '../models.dart';
import '../state/auth_controller.dart';

final _db = FirebaseFirestore.instance;

/// Writes the order to Firestore. The admin panel listens to `orders` in real time,
/// so the order shows up there instantly.
Future<String> createOrder({
  required AuthController auth,
  required List<CartItem> items,
  required PriceSummary summary,
  required Map<String, dynamic> address,
  required Map<String, dynamic> payment,
}) async {
  final p = auth.profile!;
  final ref = await _db.collection('orders').add({
    'userId': auth.uid,
    'userName': p['name'],
    'userEmail': p['email'],
    'userPhone': p['phone'] ?? address['phone'] ?? '',
    'userRole': auth.role,
    'businessName': p['businessName'],
    'type': auth.isDealer ? 'bulk' : 'retail',
    'items': items
        .map(
          (i) => {
            'productId': i.productId,
            'name': i.name,
            'imageUrl': i.imageUrl,
            'qty': i.qty,
            'unitPrice': i.unitPrice,
            'lineTotal': i.lineTotal,
          },
        )
        .toList(),
    'itemCount': items.fold<int>(0, (s, i) => s + i.qty),
    'subtotal': summary.subtotal,
    'shipping': summary.shipping,
    'walletUsed': summary.walletUsed,
    'total': summary.total,
    'address': address,
    'payment': payment,
    'status': 'placed',
    'statusHistory': [
      {'status': 'placed', 'at': Timestamp.now()},
    ],
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });
  if (summary.walletUsed > 0) {
    await _db.collection('users').doc(auth.uid).update({'walletBalance': FieldValue.increment(-summary.walletUsed)});
  }
  return ref.id;
}

Future<void> cancelOrder(String id) => _db.collection('orders').doc(id).update({
  'status': 'cancelled',
  'statusHistory': FieldValue.arrayUnion([
    {'status': 'cancelled', 'at': Timestamp.now()},
  ]),
  'updatedAt': FieldValue.serverTimestamp(),
});

Future<String> bookService({
  required AuthController auth,
  required String type,
  required String productName,
  required DateTime date,
  required String slot,
  required Map<String, dynamic> address,
  required String notes,
}) async {
  final p = auth.profile!;
  final ref = await _db.collection('serviceRequests').add({
    'userId': auth.uid,
    'userName': p['name'],
    'userEmail': p['email'],
    'phone': p['phone'] ?? address['phone'],
    'type': type,
    'productName': productName,
    'preferredDate': Timestamp.fromDate(date),
    'slot': slot,
    'address': address,
    'notes': notes,
    'status': 'open',
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });
  return ref.id;
}

Future<void> cancelService(String id) =>
    _db.collection('serviceRequests').doc(id).update({'status': 'cancelled', 'updatedAt': FieldValue.serverTimestamp()});
