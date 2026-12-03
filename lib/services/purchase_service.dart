import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/purchase.dart';
import 'auth_service.dart';

class PurchaseService {
  static final _db = FirebaseFirestore.instance;

  static Future<List<Purchase>> getPurchases() async {
    try {
      final currentUser = await AuthService.getCurrentUser();
      final roomId = currentUser["room_id"];
      if (roomId == null) return [];

      final snapshot = await _db.collection('purchases')
          .where('room_id', isEqualTo: roomId)
          .get();

      final list = snapshot.docs.map((doc) {
        final data = doc.data();
        String createdAtStr = DateTime.now().toIso8601String();
        if (data['created_at'] is Timestamp) {
          createdAtStr = (data['created_at'] as Timestamp).toDate().toIso8601String();
        } else if (data['created_at'] is String) {
          createdAtStr = data['created_at'];
        }
        
        List<String>? sharedWithList;
        if (data['shared_with'] is List) {
          sharedWithList = (data['shared_with'] as List).map((e) => e.toString()).toList();
        }
        
        final double amt = (data['amount'] is num) ? (data['amount'] as num).toDouble() : 0.0;
        final buyerId = (data['buyerId'] ?? data['buyer_id'] ?? '').toString();

        final json = {
          'id': doc.id,
          'description': data['description'] ?? '',
          'amount': amt,
          'buyer_id': buyerId,
          'created_at': createdAtStr,
          'shared_with': sharedWithList,
        };
        return Purchase.fromJson(json);
      }).toList();

      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      print("Error in getPurchases: $e");
      rethrow;
    }
  }

  static Future<void> createPurchase(
    String description,
    double amount, {
    List<String>? sharedWith,
    DateTime? date,
  }) async {
    final currentUser = await AuthService.getCurrentUser();
    final roomId = currentUser["room_id"];
    final uid = await AuthService.getToken();
    
    final Map<String, dynamic> data = {
      "description": description,
      "amount": amount,
      "buyerId": uid,
      "buyer_id": uid,
      "room_id": roomId,
      // Nếu có ngày từ OCR thì dùng, không thì dùng server timestamp
      "created_at": date != null
          ? Timestamp.fromDate(date)
          : FieldValue.serverTimestamp(),
    };
    
    if (sharedWith != null && sharedWith.isNotEmpty) {
      data["shared_with"] = sharedWith;
    }
    await _db.collection('purchases').add(data);
  }

  static Future<void> createPurchasesBatch(
    List<Map<String, dynamic>> items, {
    List<String>? sharedWith,
    DateTime? date,
  }) async {
    final currentUser = await AuthService.getCurrentUser();
    final roomId = currentUser["room_id"];
    final uid = await AuthService.getToken();

    final batch = _db.batch();
    for (final item in items) {
      final docRef = _db.collection('purchases').doc();
      final Map<String, dynamic> data = {
        "description": item["description"],
        "amount": item["amount"],
        "buyerId": uid,
        "buyer_id": uid,
        "room_id": roomId,
        "created_at": date != null
            ? Timestamp.fromDate(date)
            : FieldValue.serverTimestamp(),
      };
      if (sharedWith != null && sharedWith.isNotEmpty) {
        data["shared_with"] = sharedWith;
      }
      batch.set(docRef, data);
    }
    await batch.commit();
  }

  static Future<void> deletePurchase(String id) async {
    await _db.collection('purchases').doc(id).delete();
  }

  static Future<void> updatePurchase(
    String id,
    String description,
    double amount,
    {List<String>? sharedWith}
  ) async {
    final Map<String, dynamic> data = {
      "description": description,
      "amount": amount,
    };
    if (sharedWith != null && sharedWith.isNotEmpty) {
      data["shared_with"] = sharedWith;
    } else {
      data["shared_with"] = FieldValue.delete();
    }
    await _db.collection('purchases').doc(id).update(data);
  }
}
