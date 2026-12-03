import 'gemini_receipt_service.dart';

/// Kết quả phân tích hóa đơn từ Gemini AI Cloud
class ReceiptScanResult {
  final String rawText;
  final double? totalAmount;
  final DateTime? receiptDate;
  final String? storeName;
  final List<ReceiptLineItem> lineItems;

  ReceiptScanResult({
    required this.rawText,
    this.totalAmount,
    this.receiptDate,
    this.storeName,
    this.lineItems = const [],
  });
}

class ReceiptLineItem {
  final String name;
  final int quantity;
  final double? unitPrice;
  final double? totalPrice;

  ReceiptLineItem({
    required this.name,
    this.quantity = 1,
    this.unitPrice,
    this.totalPrice,
  });

  /// Giá thực tế dùng để lưu (total ưu tiên hơn unit*qty)
  double get effectivePrice {
    if (totalPrice != null && totalPrice! > 0) return totalPrice!;
    if (unitPrice != null && unitPrice! > 0) return unitPrice! * quantity;
    return 0;
  }

  /// Hiển thị dạng "Tên x2"
  String get displayName => quantity > 1 ? '$name x$quantity' : name;
}

class OcrService {
  /// Nhận dạng văn bản và phân tích hóa đơn từ file ảnh bằng Gemini AI Multimodal.
  static Future<ReceiptScanResult> scanReceipt(
    String imagePath, {
    bool autoEnhance = true,
  }) async {
    return GeminiReceiptService.scanReceiptWithGemini(imagePath);
  }

  /// Trích xuất danh sách mặt hàng từ hóa đơn dạng bảng (Table layout) hoặc dạng tự do
  /// Hỗ trợ cả 2 dạng hóa đơn mẫu:
  /// 1. Mẫu nhà hàng: TT | Thực đơn | ĐV | SL | Đơn giá | Thành tiền
  /// 2. Mẫu chung cư/phí dịch vụ: STT | Nội dung | Đơn giá | SL | Hệ số | Thành tiền
  static List<ReceiptLineItem> _extractLineItems(String structuredText) {
    final items = <ReceiptLineItem>[];
    final lines = structuredText.split('\n');

    final skipKeywords = [
      'total', 'tổng', 'thanh toán', 'tong', 'tax', 'thuế', 'vat',
      'discount', 'giảm giá', 'chiet khau', 'chiết khấu', 'tiền thừa',
      'tiền thối', 'khách đưa', 'subtotal', 'sub total', 'grand', 'amount', 'cộng',
      'payment', 'mặt hàng', 'tên hàng', 'đơn giá', 'số lượng', 'thành tiền',
      'sl', 'đg', 'tt', 'item', 'price', 'qty', 'cảm ơn', 'hẹn gặp lại',
      'wifi', 'pass', 'hotline', 'mst', 'bàn số', 'thu ngân', 'tạm tính',
      'nợ cũ', 'đã thanh toán', 'phải thanh toán', 'must pay', 'tiền thanh toán',
      'thông báo', 'thong bao', 'notice', 'notices',
      'địa chỉ', 'dia chi', 'address',
      'kính gửi', 'kinh gui', 'khách hàng', 'khach hang',
      'số tài khoản', 'so tai khoan', 'stk', 'ngân hàng', 'ngan hang',
      'chủ tài khoản', 'chu tai khoan',
      'người lập', 'nguoi lap', 'người thu', 'nguoi thu', 'thủ quỹ', 'thu quy',
      'chữ ký', 'chu ky', 'kế toán', 'ke toan', 'phiếu thu', 'phieu thu',
      'giấy báo', 'giay bao',
    ];

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty || line.length < 3) continue;

      final norm = removeDiacritics(line).toLowerCase();
      if (skipKeywords.any((k) => norm.contains(k))) continue;

      // Bỏ qua dòng ngày tháng (ví dụ: "Ngày 25 tháng 9 năm 2026", "25/09/2026")
      if (norm.contains(RegExp(r'\bngay\s*\.?\s*thang\b')) ||
          norm.contains(RegExp(r'\bngay\s+\d{1,2}\s+thang\b')) ||
          RegExp(r'^\s*(?:ngay|date)?\s*[:.]?\s*\d{1,2}[/\-.]\d{1,2}[/\-.]\d{2,4}\s*$').hasMatch(norm)) {
        continue;
      }

      // 1. Dùng thuật toán bóc tách hàng bảng (Table Row Parser)
      final parsedItem = _parseTableRow(line);
      if (parsedItem != null) {
        items.add(parsedItem);
        continue;
      }

      // 2. Xử lý Hóa đơn 2 dòng (Multi-line item pairing):
      if (i + 1 < lines.length) {
        final nextLine = lines[i + 1].trim();
        final nextNorm = removeDiacritics(nextLine).toLowerCase();
        if (_isValidItemName(line) &&
            !_hasPriceAtEnd(line) &&
            !skipKeywords.any((k) => nextNorm.contains(k))) {
          final multiLineMatch = RegExp(
            r'^(?:[xX*×\s]*(\d{1,2})\s*[xX*×\s]+)?([0-9OoIlSBs.,\s]+)(?:\s+([0-9OoIlSBs.,\s]+))?\s*$',
          ).firstMatch(nextLine);

          if (multiLineMatch != null) {
            final qty = int.tryParse(multiLineMatch.group(1) ?? '1') ?? 1;
            final num1 = _cleanAmount(multiLineMatch.group(2)!);
            final num2 = multiLineMatch.group(3) != null
                ? _cleanAmount(multiLineMatch.group(3)!)
                : null;

            if (num1 != null && num1 >= 500) {
              final double unit = num1;
              final double total = num2 ?? (unit * qty);
              items.add(ReceiptLineItem(
                name: line,
                quantity: qty,
                unitPrice: unit,
                totalPrice: total,
              ));
              i++;
            }
          }
        }
      }
    }

    return items;
  }

  /// Thuật toán bóc tách một dòng trong bảng hóa đơn
  static ReceiptLineItem? _parseTableRow(String line) {
    var s = line.trim();
    if (s.isEmpty) return null;

    s = s.replaceFirst(RegExp(r'^\d{1,2}[\s.)\-]+\s*'), '');

    final priceRegex = RegExp(
      r'(?<!\d)(\d{1,3}(?:(?:[.,]| (?=\d{3}(?!\d)))\d{3})+(?:[.,]\d{1,2})?|\d{4,10})(?!\d)',
    );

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
        if (val != null && val >= 500 && !_isLikelyYear(val, s, m)) {
          priceMatches.add(m);
        }
      }
    }

    if (priceMatches.isEmpty) return null;

    final lastMatch = priceMatches.last;
    final totalPrice = _cleanAmount(lastMatch.group(0)!)!;

    double? unitPrice;
    int quantity = 1;
    String name;

    if (priceMatches.length >= 2) {
      final firstPriceMatch = priceMatches[priceMatches.length - 2];
      unitPrice = _cleanAmount(firstPriceMatch.group(0)!);

      final beforeFirstPrice = s.substring(0, firstPriceMatch.start).trim();
      final betweenPrices = s.substring(firstPriceMatch.end, lastMatch.start).trim();

      final qBetween = _extractQuantity(betweenPrices);
      if (qBetween != null) {
        quantity = qBetween.round();
        name = _cleanItemName(beforeFirstPrice);
      } else {
        final qBefore = _extractQuantity(beforeFirstPrice);
        if (qBefore != null) {
          quantity = qBefore.round();
          name = _cleanItemName(_stripTrailingQuantityAndUnit(beforeFirstPrice));
        } else {
          name = _cleanItemName(beforeFirstPrice);
        }
      }
    } else {
      final beforeTotal = s.substring(0, lastMatch.start).trim();
      final qBefore = _extractQuantity(beforeTotal);
      if (qBefore != null) {
        quantity = qBefore.round();
        name = _cleanItemName(_stripTrailingQuantityAndUnit(beforeTotal));
      } else {
        name = _cleanItemName(beforeTotal);
      }
    }

    if (!_isValidItemName(name)) return null;

    return ReceiptLineItem(
      name: name,
      quantity: quantity > 0 ? quantity : 1,
      unitPrice: unitPrice,
      totalPrice: totalPrice,
    );
  }

  /// Kiểm tra xem một số có khả năng cao là năm thay vì tiền tệ
  static bool _isLikelyYear(double val, String lineText, RegExpMatch match) {
    if (val >= 2018 && val <= 2035) {
      final norm = removeDiacritics(lineText).toLowerCase();
      final beforeMatch = lineText.substring(0, match.start);
      if (beforeMatch.endsWith('/') || beforeMatch.endsWith('-') || beforeMatch.endsWith('.')) {
        return true;
      }
      if (norm.contains(RegExp(r'\b(ngay|thang|nam|date|year|month|sep|oct|nov|dec|jan|feb|mar|apr|may|jun|jul|aug)\b'))) {
        return true;
      }
      if (norm.contains('thong bao') || norm.contains('notice') || norm.contains('dia chi') || norm.contains('address')) {
        return true;
      }
      final raw = match.group(0)!;
      if (!raw.contains('.') && !raw.contains(' ') && !raw.contains(',')) {
        return true;
      }
    }
    return false;
  }

  static double? _extractQuantity(String text) {
    if (text.isEmpty) return null;
    final m = RegExp(r'(?:[xX*×\s]|^)(\d{1,3}(?:[.,]\d{1,2})?)[,.]?(?:\s|$)').firstMatch(text);
    if (m != null) {
      final s = m.group(1)!.replaceAll(',', '.');
      final val = double.tryParse(s);
      if (val != null && val > 0 && val <= 999) return val;
    }
    return null;
  }

  static String _stripTrailingQuantityAndUnit(String text) {
    var s = text.trim();
    s = s.replaceFirst(RegExp(r'\s*(\d{1,3}(?:[.,]\d{1,2})?)[,.]?\s*$'), '');
    s = s.replaceFirst(
      RegExp(
        r'[\s/]+(?:kg|Kg|KG|đĩa|dia|Dia|bát|bat|lon|Lon|chai|Chai|cái|cai|hop|hộp|suất|suat)\b[\s/]*$',
        caseSensitive: false,
      ),
      '',
    );
    return s.trim();
  }

  static String _cleanItemName(String raw) {
    var s = raw.trim();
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

  static bool _isValidItemName(String name) {
    if (name.length < 2 || name.length > 80) return false;
    final norm = removeDiacritics(name).toLowerCase().trim();

    if (norm.contains('thong bao') ||
        norm.contains('notices of fee') ||
        norm.contains('notice of fee') ||
        norm.contains('phieu thu') ||
        norm.contains('giay bao') ||
        norm.contains('ngay... thang') ||
        norm.contains('ngay thang nam') ||
        norm.contains('nguoi lap') ||
        norm.contains('chu ky') ||
        norm.contains('thu quy') ||
        norm.contains('ke toan')) {
      return false;
    }

    final invalidPrefixes = [
      'dia chi', 'address', 'dc:', 'd/c:', 'so dt', 'hotline',
      'kinh gui', 'dear', 'khach hang', 'customer',
      'ngay ', 'date', 'thoi gian', 'time',
      'tong cong', 'total', 'thanh toan', 'so tai khoan', 'stk',
    ];
    if (invalidPrefixes.any((p) => norm.startsWith(p))) {
      return false;
    }

    if (RegExp(r'^\d+[a-zA-Z]?[\s,.-]').hasMatch(norm) &&
        norm.contains(RegExp(r'\b(alley|ngo|ngach|pho|duong|ward|district|hanoi|hcm)\b'))) {
      return false;
    }

    if (!RegExp(r'[A-Za-z\u00C0-\u1EF9]').hasMatch(name)) return false;
    if (RegExp(r'^[\d\s/\-.,:*#@+=()]+$').hasMatch(name)) return false;
    return true;
  }

  static bool _hasPriceAtEnd(String line) {
    return RegExp(r'\d{1,3}(?:[.,\s]\d{3})*\s*$').hasMatch(line);
  }

  /// Chuẩn hóa số tiền về double, loại bỏ mọi dấu phân cách hàng nghìn (chấm, phẩy, khoảng trắng)
  static double? _cleanAmount(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return null;

    s = s.replaceAll(RegExp(r'[đĐ$₫]|VND|vnd', caseSensitive: false), '').trim();
    if (s.isEmpty) return null;

    if (RegExp(r'^[0-9OoIlSBs.,\s]+$').hasMatch(s)) {
      s = s
          .replaceAll(RegExp(r'[Oo]'), '0')
          .replaceAll(RegExp(r'[Il|!]'), '1')
          .replaceAll(RegExp(r'[Ss]'), '5')
          .replaceAll(RegExp(r'[B]'), '8');
    }

    s = s.replaceAll(RegExp(r'[.,\s](?=\d{3}(?!\d))'), '');
    s = s.replaceAll(',', '.');

    final val = double.tryParse(s.trim());
    if (val != null) {
      if (s.startsWith('0') && s.length >= 10) return null;
      return val;
    }
    return null;
  }

  /// Parse chuỗi số tiền về double (Public helper)
  static double? parseAmount(String? s) => s != null ? _cleanAmount(s) : null;

  /// Bóc tách các dòng sản phẩm (dành cho kiểm thử)
  static List<ReceiptLineItem> extractLineItemsForTesting(String text) =>
      _extractLineItems(text);

  /// Chuẩn hóa bỏ dấu tiếng Việt để tìm kiếm chính xác
  static String removeDiacritics(String str) {
    const withDia =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ'
        'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ';
    const withoutDia =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd'
        'AAAAAAAAAAAAAAAAAEEEEEEEEEEEIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYYD';

    var result = str;
    for (int i = 0; i < withDia.length; i++) {
      result = result.replaceAll(withDia[i], withoutDia[i]);
    }
    return result;
  }

  static void dispose() {
    // Không còn ML Kit cần giải phóng tài nguyên
  }
}
