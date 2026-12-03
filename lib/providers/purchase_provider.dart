import 'package:flutter/material.dart';
import '../models/purchase.dart';
import '../services/purchase_service.dart';

class PurchaseProvider extends ChangeNotifier {
  List<Purchase> _purchase = [];
  bool _isLoading = false;

  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  List<Purchase> get purchase => _purchase;
  bool get isLoading => _isLoading;
  int get selectedMonth => _selectedMonth;
  int get selectedYear => _selectedYear;

  List<Purchase> get currentMonthPurchases {
    return _purchase.where((p) {
      // createdAt is typically in UTC, might need to convert to local if needed,
      // but p.createdAt.month works fine for this level.
      return p.createdAt.month == _selectedMonth &&
             p.createdAt.year == _selectedYear;
    }).toList();
  }

  void setSelectedMonthYear(int month, int year) {
    _selectedMonth = month;
    _selectedYear = year;
    notifyListeners();
  }

  void resetToCurrentMonth() {
    _selectedMonth = DateTime.now().month;
    _selectedYear = DateTime.now().year;
    notifyListeners();
  }

  void previousMonth() {
    if (_selectedMonth == 1) {
      _selectedMonth = 12;
      _selectedYear--;
    } else {
      _selectedMonth--;
    }
    notifyListeners();
  }

  void nextMonth() {
    if (_selectedMonth == 12) {
      _selectedMonth = 1;
      _selectedYear++;
    } else {
      _selectedMonth++;
    }
    notifyListeners();
  }

  Future<void> loadPurchases() async {
    _isLoading = true;
    notifyListeners();

    try {
      _purchase = await PurchaseService.getPurchases();
    } catch (e) {
      print("Error in loadPurchases: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addPurchase(
    String description,
    double amount, {
    List<String>? sharedWith,
    DateTime? date,
  }) async {
    await PurchaseService.createPurchase(
      description,
      amount,
      sharedWith: sharedWith,
      date: date,
    );
    if (date != null) {
      _selectedMonth = date.month;
      _selectedYear = date.year;
    }
    await loadPurchases();
  }

  Future<void> addPurchasesBatch(
    List<Map<String, dynamic>> items, {
    List<String>? sharedWith,
    DateTime? date,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      await PurchaseService.createPurchasesBatch(
        items,
        sharedWith: sharedWith,
        date: date,
      );
      if (date != null) {
        _selectedMonth = date.month;
        _selectedYear = date.year;
      }
      await loadPurchases();
    } catch (e) {
      print("Error in addPurchasesBatch: $e");
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updatePurchase(String id, String description, double amount, {List<String>? sharedWith}) async {
    await PurchaseService.updatePurchase(id, description, amount, sharedWith: sharedWith);
    await loadPurchases();
  }

  Future<void> deletePurchase(String id) async {
    await PurchaseService.deletePurchase(id);
    await loadPurchases();
  }
}
