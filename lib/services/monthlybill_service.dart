import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/monthlybill.dart';
import 'auth_service.dart';

class MonthlyBillService {
  static final _db = FirebaseFirestore.instance;

  static Future<List<MonthlyBill>> getBills() async {
    final currentUser = await AuthService.getCurrentUser();
    final roomId = currentUser["room_id"];
    if (roomId == null) return [];

    final snapshot = await _db.collection('bills')
        .where('room_id', isEqualTo: roomId)
        .get();

    final bills = snapshot.docs.map((doc) {
      final data = doc.data();
      data['id'] = doc.id;
      return MonthlyBill.fromJson(data);
    }).toList();

    // Sắp xếp giảm dần theo năm, tháng, ngày tạo trong bộ nhớ (không cần tạo Composite Index trên Firestore)
    bills.sort((a, b) {
      final yearCompare = b.year.compareTo(a.year);
      if (yearCompare != 0) return yearCompare;
      final monthCompare = b.month.compareTo(a.month);
      if (monthCompare != 0) return monthCompare;
      return b.createdAt.compareTo(a.createdAt);
    });

    return bills;
  }

  static Future<void> createBill({
    int? month,
    int? year,
    int electricityQuantity = 0,
    int waterQuantity = 0,
    int rentAmount = 0,
    int otherAmount = 0,
    int wifiAmount = 0,
    int parkingAmount = 0,
    int electricityPrice = 3500,
    int waterPrice = 25000,
  }) async {
    final currentUser = await AuthService.getCurrentUser();
    final roomId = currentUser["room_id"];
    if (roomId == null) throw Exception("Bạn chưa tham gia phòng nào");

    final now = DateTime.now();
    await _db.collection('bills').add({
      'room_id': roomId,
      'month': month ?? now.month,
      'year': year ?? now.year,
      'electricity_quantity': electricityQuantity,
      'water_quantity': waterQuantity,
      'rent_amount': rentAmount,
      'other_amount': otherAmount,
      'wifi_amount': wifiAmount,
      'parking_amount': parkingAmount,
      'electricity_price': electricityPrice,
      'water_price': waterPrice,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> updateBill(
    String id,
    int electricityQuantity,
    int waterQuantity,
    int rentAmount,
    int otherAmount,
    int wifiAmount,
    int parkingAmount,
    int electricityPrice,
    int waterPrice,
  ) async {
    await _db.collection('bills').doc(id).update({
      'electricity_quantity': electricityQuantity,
      'water_quantity': waterQuantity,
      'rent_amount': rentAmount,
      'other_amount': otherAmount,
      'wifi_amount': wifiAmount,
      'parking_amount': parkingAmount,
      'electricity_price': electricityPrice,
      'water_price': waterPrice,
    });
  }

  static Future<void> deleteBill(String id) async {
    await _db.collection('bills').doc(id).delete();
  }
}
