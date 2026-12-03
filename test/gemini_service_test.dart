import 'package:flutter_test/flutter_test.dart';
import 'package:expense_flutter/services/gemini_receipt_service.dart';

void main() {
  test('GeminiReceiptService handles empty key gracefully', () async {
    expect(
      () => GeminiReceiptService.testConnection(''),
      throwsA(isA<Exception>()),
    );
  });
}
