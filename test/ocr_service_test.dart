import 'package:flutter_test/flutter_test.dart';
import 'package:expense_flutter/services/ocr_service.dart';

void main() {
  group('OcrService parser tests', () {
    test('removeDiacritics converts Vietnamese text accurately', () {
      expect(
        OcrService.removeDiacritics('TỔNG CỘNG THANH TOÁN'),
        'TONG CONG THANH TOAN',
      );
      expect(
        OcrService.removeDiacritics('Cà phê sữa đá & Bánh mì patê'),
        'Ca phe sua da & Banh mi pate',
      );
      expect(
        OcrService.removeDiacritics('Tiền thối lại: 15.000đ'),
        'Tien thoi lai: 15.000d',
      );
    });

    test('parseAmount parses Vietnamese currency formats', () {
      expect(OcrService.parseAmount('25.000'), 25000.0);
      expect(OcrService.parseAmount('1.500.000đ'), 1500000.0);
      expect(OcrService.parseAmount('35,000 VND'), 35000.0);
      expect(OcrService.parseAmount('120 000'), 120000.0);
    });

    test('ReceiptLineItem calculation', () {
      final item1 = ReceiptLineItem(name: 'Trà đào', quantity: 2, unitPrice: 30000);
      expect(item1.effectivePrice, 60000);
      expect(item1.displayName, 'Trà đào x2');

      final item2 = ReceiptLineItem(
        name: 'Bánh ngọt',
        quantity: 1,
        unitPrice: 25000,
        totalPrice: 25000,
      );
      expect(item2.effectivePrice, 25000);
      expect(item2.displayName, 'Bánh ngọt');
    });
  });
}
