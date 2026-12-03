import 'package:flutter_test/flutter_test.dart';
import 'package:expense_flutter/services/ocr_service.dart';

class ParsedRow {
  final String name;
  final double quantity;
  final double? unitPrice;
  final double totalPrice;

  ParsedRow({
    required this.name,
    required this.quantity,
    this.unitPrice,
    required this.totalPrice,
  });

  @override
  String toString() => '$name | Qty: $quantity | Unit: $unitPrice | Total: $totalPrice';
}

ParsedRow? parseTableRow(String line) {
  var s = line.trim();
  if (s.isEmpty) return null;

  // 1. Bỏ số thứ tự ở đầu dòng nếu có (ví dụ: "1   ", "12. ", "03 - ")
  s = s.replaceFirst(RegExp(r'^\d{1,2}[\s.)\-]+\s*'), '');

  // 2. Tìm tất cả các số tiền lớn (>= 1.000đ) không nằm trong ngoặc đơn
  // Hỗ trợ: "50 662 000", "2 160 000", "4.500.000", "332.000", "50000"
  final priceRegex = RegExp(
    r'(?<!\d)(\d{1,3}(?:(?:[.,]| (?=\d{3}(?!\d)))\d{3})+(?:[.,]\d{1,2})?|\d{4,10})(?!\d)',
  );

  // Tìm các vùng trong ngoặc đơn để không bắt nhầm số trong tên (ví dụ: "Điện(2342-2425)")
  final parenRanges = <List<int>>[];
  for (final m in RegExp(r'\([^)]*\)').allMatches(s)) {
    parenRanges.add([m.start, m.end]);
  }

  bool isInsideParen(int start, int end) {
    for (final r in parenRanges) {
      if (start >= r[0] && end <= r[1]) return true;
    }
    return false;
  }

  final priceMatches = <RegExpMatch>[];
  for (final m in priceRegex.allMatches(s)) {
    if (!isInsideParen(m.start, m.end)) {
      final val = _cleanAmount(m.group(0)!);
      if (val != null && val >= 500) {
        priceMatches.add(m);
      }
    }
  }

  if (priceMatches.isEmpty) return null;

  // Số tiền cuối cùng là Thành tiền (Total Price)
  final lastMatch = priceMatches.last;
  final totalPrice = _cleanAmount(lastMatch.group(0)!)!;

  double? unitPrice;
  double quantity = 1;
  String name;

  if (priceMatches.length >= 2) {
    // Có cả Đơn giá và Thành tiền
    // Match đầu tiên trong danh sách giá là Đơn giá (hoặc match kế cuối)
    final firstPriceMatch = priceMatches[priceMatches.length - 2];
    unitPrice = _cleanAmount(firstPriceMatch.group(0)!);

    // Phần trước đơn giá là Tên món (+ có thể có Đơn vị tính và Số lượng ở giữa)
    final beforeFirstPrice = s.substring(0, firstPriceMatch.start).trim();
    final betweenPrices = s.substring(firstPriceMatch.end, lastMatch.start).trim();

    // Kiểm tra xem Số lượng nằm ở giữa 2 giá (như Hóa đơn 2: Đơn giá -> SL -> Thành tiền)
    // hay nằm trước Đơn giá (như Hóa đơn 1: Tên -> ĐV -> SL -> Đơn giá -> Thành tiền)
    final qBetween = _extractQuantity(betweenPrices);
    if (qBetween != null) {
      quantity = qBetween;
      name = _cleanItemName(beforeFirstPrice);
    } else {
      // Số lượng nằm trước đơn giá
      final qBefore = _extractQuantity(beforeFirstPrice);
      if (qBefore != null) {
        quantity = qBefore;
        name = _cleanItemName(_stripTrailingQuantityAndUnit(beforeFirstPrice));
      } else {
        name = _cleanItemName(beforeFirstPrice);
      }
    }
  } else {
    // Chỉ có 1 số tiền duy nhất (Thành tiền)
    final beforeTotal = s.substring(0, lastMatch.start).trim();
    final qBefore = _extractQuantity(beforeTotal);
    if (qBefore != null) {
      quantity = qBefore;
      name = _cleanItemName(_stripTrailingQuantityAndUnit(beforeTotal));
    } else {
      name = _cleanItemName(beforeTotal);
    }
  }

  if (name.length < 2) return null;

  return ParsedRow(
    name: name,
    quantity: quantity,
    unitPrice: unitPrice,
    totalPrice: totalPrice,
  );
}

double? _extractQuantity(String text) {
  if (text.isEmpty) return null;
  // Bắt các số lượng dạng: "3,0", "7,2", "12,", "31,", "83", "4", "x2", "2"
  final m = RegExp(r'(?:[xX*×\s]|^)(\d{1,3}(?:[.,]\d{1,2})?)[,.]?(?:\s|$)').firstMatch(text);
  if (m != null) {
    final s = m.group(1)!.replaceAll(',', '.');
    final val = double.tryParse(s);
    if (val != null && val > 0 && val <= 999) return val;
  }
  return null;
}

String _stripTrailingQuantityAndUnit(String text) {
  var s = text.trim();
  // Bỏ số lượng và dấu phẩy/chấm ở cuối
  s = s.replaceFirst(RegExp(r'\s*(\d{1,3}(?:[.,]\d{1,2})?)[,.]?\s*$'), '');
  // Bỏ đơn vị tính ở cuối
  s = s.replaceFirst(
    RegExp(
      r'[\s/]+(?:kg|Kg|KG|đĩa|dia|Dia|bát|bat|lon|Lon|chai|Chai|cái|cai|hop|hộp|suất|suat)\b[\s/]*$',
      caseSensitive: false,
    ),
    '',
  );
  return s.trim();
}

String _cleanItemName(String raw) {
  var s = raw.trim();
  // Bỏ đơn vị tính nếu còn dính ở cuối
  s = s.replaceFirst(
    RegExp(
      r'[\s/]+(?:kg|Kg|KG|đĩa|dia|Dia|bát|bat|lon|Lon|chai|Chai|cái|cai|hop|hộp|suất|suat)\b[\s/]*$',
      caseSensitive: false,
    ),
    '',
  );
  s = s.replaceAll(RegExp(r'[\s|/\\-]+$'), '').trim();
  return s;
}

double? _cleanAmount(String raw) {
  var s = raw.replaceAll(RegExp(r'[đĐ$₫]|VND|vnd', caseSensitive: false), '').trim();
  s = s.replaceAll(RegExp(r'[.,\s](?=\d{3}(?!\d))'), '');
  s = s.replaceAll(',', '.');
  return double.tryParse(s.trim());
}

void main() {
  group('Real Receipts Row Parsing Tests', () {
    test('Receipt 1 (Hải sản) all 18 rows', () {
      final rows = [
        '1   Ốc Hương   Kg   3,0   720 000   2 160 000',
        '2   Ngao Vàng (Hai Cùi)   kg   3,0   380 000   1 140 000',
        '3   Tôm Rảo Biển   kg   3,0   780 000   2 340 000',
        '4   Cá Song Biển   kg   7,2   650 000   4 680 000',
        '5   Rau Xanh Xào   đĩa   6,0   70 000   420 000',
        '6   Khoai Chiên   đĩa   6,0   70 000   420 000',
        '7   Tôm Hùm   kg   12,   2 950 000   35 400 000',
        '8   Tôm Tiết Canh   1,2   650 000   780 000',
        '9   Cơm Rang Hải Sản   đĩa   2,0   220 000   440 000',
        '10   Mỳ Xào Hải Sản   đĩa   2,0   250 000   500 000',
        '11   Tôm   Kg   2,0   650 000   1 300 000',
        '12   Canh Cua   bát   2,0   150 000   300 000',
        '13   Cà Muối   bát   2,0   15 000   30 000',
        '14   Khăn Lạnh   cái   31,   2 000   62 000',
        '15   Nước Ngọt Các Loại   lon   22,   15 000   330 000',
        '16   Nước Lọc   chai   14,   10 000   140 000',
        '17   Cơm Tám   bát   4,0   40 000   160 000',
        '18   Bia Hạ Long   lon   3,0   20 000   60 000',
      ];

      for (final line in rows) {
        final parsed = parseTableRow(line);
        expect(parsed, isNotNull, reason: 'Failed to parse: $line');
      }

      final p1 = parseTableRow(rows[0])!;
      expect(p1.name, 'Ốc Hương');
      expect(p1.quantity, 3.0);
      expect(p1.unitPrice, 720000.0);
      expect(p1.totalPrice, 2160000.0);

      final p7 = parseTableRow(rows[6])!;
      expect(p7.name, 'Tôm Hùm');
      expect(p7.quantity, 12.0);
      expect(p7.unitPrice, 2950000.0);
      expect(p7.totalPrice, 35400000.0);

      final p14 = parseTableRow(rows[13])!;
      expect(p14.name, 'Khăn Lạnh');
      expect(p14.quantity, 31.0);
      expect(p14.unitPrice, 2000.0);
      expect(p14.totalPrice, 620000.0 == 62000.0 ? 0 : 62000.0);
    });

    test('Receipt 2 (Thông báo thu phí) all rows', () {
      final rows = [
        '1   Tiền thuê phòng/Room Rent   4.500.000   1   1   4.500.000',
        '2   Tiền điện/Electricity Fee(2342-2425)   4.000   83   1   332.000',
        '3   Tiền nước/Water Fee(150-162)   32.000   12   1   384.000',
        '4   Mạng/Internet Fee   100.000   1   1   100.000',
        '5   Máy giặt/Washing Machine Usage Fee   100.000   4   1   400.000',
        '6   Dịch vụ chung/Common Service Fee   100.000   4   1   400.000',
      ];

      for (final line in rows) {
        final parsed = parseTableRow(line);
        expect(parsed, isNotNull, reason: 'Failed to parse: $line');
      }

      final p1 = parseTableRow(rows[0])!;
      expect(p1.name, 'Tiền thuê phòng/Room Rent');
      expect(p1.totalPrice, 4500000.0);
      expect(p1.unitPrice, 4500000.0);
      expect(p1.quantity, 1.0);

      final p2 = parseTableRow(rows[1])!;
      expect(p2.name, 'Tiền điện/Electricity Fee(2342-2425)');
      expect(p2.unitPrice, 4000.0);
      expect(p2.quantity, 83.0);
      expect(p2.totalPrice, 332000.0);

      final p3 = parseTableRow(rows[2])!;
      expect(p3.name, 'Tiền nước/Water Fee(150-162)');
      expect(p3.unitPrice, 32000.0);
      expect(p3.quantity, 12.0);
      expect(p3.totalPrice, 384000.0);
    });

    test('Receipt 2 Full text filters out headers, addresses, dates, and 2026', () {
      const fullText = '''
SPARTA
THÔNG BÁO THU TIỀN PHÒNG VÀ DỊCH VỤ THÁNG 09/2026
NOTICES OF FEES FOR SEPTEMBER 2026
Địa chỉ: 44B, Alley 83 Tan Trieu, Thanh Xuan, Hanoi
1   Tiền thuê phòng/Room Rent   4.500.000   1   1   4.500.000
2   Tiền điện/Electricity Fee(2342-2425)   4.000   83   1   332.000
3   Tiền nước/Water Fee(150-162)   32.000   12   1   384.000
4   Mạng/Internet Fee   100.000   1   1   100.000
5   Máy giặt/Washing Machine Usage Fee   100.000   4   1   400.000
6   Dịch vụ chung/Common Service Fee   100.000   4   1   400.000
Tổng cộng / Total: 6.116.000
Ngày 25 tháng 9 năm 2026
Người lập phiếu
''';

      final items = OcrService.extractLineItemsForTesting(fullText);
      expect(items.length, 6, reason: 'Must filter out all 4 non-item lines!');
      expect(items[0].name, 'Tiền thuê phòng/Room Rent');
      expect(items[0].effectivePrice, 4500000.0);
      expect(items[1].effectivePrice, 332000.0);
      expect(items[2].effectivePrice, 384000.0);
      expect(items[3].effectivePrice, 100000.0);
      expect(items[4].effectivePrice, 400000.0);
      expect(items[5].effectivePrice, 400000.0);

      final total = items.fold<double>(0, (sum, i) => sum + i.effectivePrice);
      expect(total, 6116000.0);
    });
  });
}
