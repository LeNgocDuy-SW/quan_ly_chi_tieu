import 'package:cloud_firestore/cloud_firestore.dart';

class MonthlyBill {
  final String id;
  final int electricityQuantity;
  final int waterQuantity;
  final int rentAmount;
  final int otherAmount;
  final int wifiAmount;
  final int parkingAmount;
  final int month;
  final int year;
  final int waterPrice;
  final int electricityPrice;
  final DateTime createdAt;

  MonthlyBill({
    required this.id,
    required this.electricityQuantity,
    required this.waterQuantity,
    required this.rentAmount,
    required this.otherAmount,
    required this.wifiAmount,
    required this.parkingAmount,
    required this.month,
    required this.year,
    required this.waterPrice,
    required this.electricityPrice,
    required this.createdAt,
  });

  factory MonthlyBill.fromJson(Map<String, dynamic> json) {
    DateTime parseCreatedAt(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
      return DateTime.now();
    }

    int parseNum(dynamic val, [int def = 0]) {
      if (val is num) return val.toInt();
      if (val is String) return int.tryParse(val) ?? def;
      return def;
    }

    return MonthlyBill(
      id: (json["id"] ?? "").toString(),
      electricityQuantity: parseNum(json["electricity_quantity"]),
      waterQuantity: parseNum(json["water_quantity"]),
      rentAmount: parseNum(json["rent_amount"]),
      otherAmount: parseNum(json["other_amount"]),
      wifiAmount: parseNum(json["wifi_amount"]),
      parkingAmount: parseNum(json["parking_amount"]),
      month: parseNum(json["month"], DateTime.now().month),
      year: parseNum(json["year"], DateTime.now().year),
      waterPrice: parseNum(json["water_price"], 25000),
      electricityPrice: parseNum(json["electricity_price"], 3500),
      createdAt: parseCreatedAt(json["created_at"]),
    );
  }
}

