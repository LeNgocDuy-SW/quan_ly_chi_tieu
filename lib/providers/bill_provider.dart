import '../models/monthlybill.dart';
import '../services/monthlybill_service.dart';
import 'package:flutter/material.dart';

class BillProvider extends ChangeNotifier {
  List<MonthlyBill> _bills = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<MonthlyBill> get bills => _bills;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadBills() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _bills = await MonthlyBillService.getBills();
    } catch (e) {
      _errorMessage = e.toString().replaceAll("Exception: ", "");
      debugPrint("Error loading bills: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addBill({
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
    await MonthlyBillService.createBill(
      month: month,
      year: year,
      electricityQuantity: electricityQuantity,
      waterQuantity: waterQuantity,
      rentAmount: rentAmount,
      otherAmount: otherAmount,
      wifiAmount: wifiAmount,
      parkingAmount: parkingAmount,
      electricityPrice: electricityPrice,
      waterPrice: waterPrice,
    );
    await loadBills();
  }

  Future<void> deleteBill(String id) async {
    await MonthlyBillService.deleteBill(id);
    await loadBills();
  }

  Future<void> getSettlement() async {
    // Removed SettlementService call
    await loadBills();
  }

  Future<void> updateBill(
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
    await MonthlyBillService.updateBill(
      id,
      electricityQuantity,
      waterQuantity,
      rentAmount,
      otherAmount,
      wifiAmount,
      parkingAmount,
      electricityPrice,
      waterPrice,
    );
    await loadBills();
  }
}
