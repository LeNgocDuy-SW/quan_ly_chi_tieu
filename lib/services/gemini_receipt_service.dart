import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'ocr_service.dart';

class GeminiReceiptService {
  static const String _prefKey = 'gemini_api_key';
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 25),
      receiveTimeout: const Duration(seconds: 40),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  /// Lấy API Key đã lưu trong SharedPreferences
  static Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString(_prefKey);
    return (key != null && key.trim().isNotEmpty) ? _sanitizeKey(key) : null;
  }

  /// Lưu API Key mới
  static Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, _sanitizeKey(key));
  }

  /// Xóa API Key
  static Future<void> clearApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKey);
  }

  static String _sanitizeKey(String raw) {
    return raw.trim().replaceAll('\n', '').replaceAll('\r', '').replaceAll(' ', '');
  }

  /// Lấy danh sách các model đang được bật và hỗ trợ generateContent cho API Key này
  static Future<List<String>> listAvailableModels(String apiKey) async {
    final cleanKey = _sanitizeKey(apiKey);
    final result = <String>[];

    for (final version in ['v1beta', 'v1']) {
      try {
        final res = await _dio.get(
          'https://generativelanguage.googleapis.com/$version/models?key=$cleanKey',
          options: Options(headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': cleanKey,
          }),
        );

        if (res.statusCode == 200 && res.data != null) {
          final list = res.data['models'] as List?;
          if (list != null) {
            for (final m in list) {
              final name = m['name']?.toString() ?? '';
              final methods = (m['supportedGenerationMethods'] as List?)
                      ?.map((e) => e.toString())
                      .toList() ??
                  [];
              if (methods.contains('generateContent')) {
                final cleanName = name.replaceFirst('models/', '');
                // Bỏ qua các model cũ đã bị Google ngừng cấp phép (báo 404)
                if (cleanName.startsWith('gemini-1.5') ||
                    cleanName.startsWith('gemini-2.0') ||
                    cleanName == 'gemini-2.5-flash' ||
                    cleanName == 'gemini-2.5-flash-lite') {
                  continue;
                }
                if (!result.contains(cleanName)) {
                  result.add(cleanName);
                }
              }
            }
          }
          if (result.isNotEmpty) break;
        }
      } catch (e) {
        debugPrint('Lỗi listModels ($version): $e');
      }
    }

    return result;
  }

  /// Kiểm tra kết nối nhanh API Key
  static Future<String> testConnection(String apiKey) async {
    final cleanKey = _sanitizeKey(apiKey);
    if (cleanKey.isEmpty) {
      throw Exception('Vui lòng nhập API Key.');
    }

    // Ưu tiên các model hoạt động nhanh và ổn định nhất
    final defaultWorking = [
      'gemini-3.5-flash',
      'gemini-3.5-flash-lite',
      'gemini-3.6-flash',
      'gemini-3.7-flash',
      'gemini-3.8-flash',
      'gemini-flash-latest',
      'gemini-flash-lite-latest',
    ];

    final testCandidates = <String>[...defaultWorking];

    // Lấy thêm từ API nếu có
    final models = await listAvailableModels(cleanKey);
    for (final m in models) {
      if (!testCandidates.contains(m)) {
        if (m.contains('flash')) {
          testCandidates.insert(2, m);
        } else {
          testCandidates.add(m);
        }
      }
    }

    DioException? lastError;
    for (final model in testCandidates) {
      for (final version in ['v1beta', 'v1']) {
        try {
          final res = await _dio.post(
            'https://generativelanguage.googleapis.com/$version/models/$model:generateContent?key=$cleanKey',
            options: Options(headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': cleanKey,
            }),
            data: {
              'contents': [
                {
                  'parts': [
                    {'text': 'ping'}
                  ]
                }
              ]
            },
          );
          if (res.statusCode == 200) {
            return '$model ($version)';
          }
        } on DioException catch (e) {
          lastError = e;
          final code = e.response?.statusCode;
          if (code == 401 || code == 403) {
            final msg = e.response?.data?['error']?['message'] ??
                'API Key không hợp lệ hoặc dự án Google Cloud chưa kích hoạt Generative Language API.';
            throw Exception('Lỗi xác thực ($code): $msg');
          }
        }
      }
    }

    if (lastError != null) {
      final msg = lastError.response?.data?['error']?['message'] ??
          lastError.message ??
          'Không thể kết nối đến máy chủ Gemini AI.';
      throw Exception('Lỗi Gemini: $msg');
    }

    throw Exception('Không tìm thấy model phù hợp cho API Key này.');
  }

  /// Quét hóa đơn qua Google Gemini Multimodal Vision API
  static Future<ReceiptScanResult> scanReceiptWithGemini(
    String imagePath, {
    String? customApiKey,
  }) async {
    final rawKey = customApiKey ?? await getApiKey();
    if (rawKey == null || rawKey.isEmpty) {
      throw Exception(
        'Chưa cấu hình Google Gemini API Key. Vui lòng nhập API Key để sử dụng tính năng quét AI Cloud.',
      );
    }
    final apiKey = _sanitizeKey(rawKey);

    // 1. Nén ảnh và chuyển sang Base64 để gửi API
    final base64Image = await _prepareImageBase64(imagePath);

    // 2. Chuẩn bị prompt trích xuất cấu trúc hóa đơn
    const prompt = '''
Bạn là chuyên gia kế toán và trợ lý số hóa hóa đơn thông minh.
Hãy đọc, phân tích toàn bộ hóa đơn/thông báo thu phí trong ảnh (kể cả ảnh chụp nghiêng, giấy nhăn, hóa đơn hải sản, siêu thị, thông báo tiền phòng, điện nước...).

Trích xuất dữ liệu thành duy nhất một chuỗi JSON hợp lệ theo cấu trúc sau (không kèm markdown ```json hay văn bản giải thích nào khác):
{
  "store_name": "Tên cửa hàng, nhà hàng hoặc tiêu đề thông báo",
  "receipt_date": "YYYY-MM-DD",
  "total_amount": 50662000,
  "items": [
    {
      "name": "Tên mặt hàng hoặc nội dung dịch vụ",
      "quantity": 3.0,
      "unit_price": 720000,
      "total_price": 2160000
    }
  ]
}

Quy tắc bắt buộc:
1. "total_amount": Là tổng tiền thanh toán thực tế (hoặc Số tiền cần thanh toán / Must pay / Tiền thanh toán). Không lấy nhầm tiền khách đưa, tiền thừa, giảm giá hay mã số thuế.
2. "items": Bóc tách toàn bộ từng dòng sản phẩm/dịch vụ có trong bảng.
3. "name": Tên món hoặc dịch vụ, loại bỏ các chỉ số đo đạc trong ngoặc hoặc số thứ tự ở đầu.
4. "quantity": Số lượng (nếu là số nguyên ví dụ 1, 2 hoặc số thập phân như 1.5, 3.0). Nếu không ghi rõ, mặc định là 1.
5. "unit_price": Đơn giá của 1 đơn vị (nếu có).
6. "total_price": Thành tiền của mặt hàng đó.
7. Định dạng tiền là số nguyên hoặc số thực không có dấu phân cách hàng nghìn (ví dụ: 50662000, không ghi "50.662.000").
''';

    // Canonical Google REST Protobuf format (lowerCamelCase)
    final requestBody = {
      'contents': [
        {
          'parts': [
            {'text': prompt},
            {
              'inlineData': {
                'mimeType': 'image/jpeg',
                'data': base64Image,
              }
            }
          ]
        }
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.1,
      }
    };

    // Danh sách model ưu tiên thử nghiệm (các model đang hoạt động thực tế trên Google AI Studio)
    final candidateModels = <String>[
      'gemini-3.5-flash',
      'gemini-3.5-flash-lite',
      'gemini-3.6-flash',
      'gemini-3.7-flash',
      'gemini-3.8-flash',
      'gemini-flash-latest',
      'gemini-flash-lite-latest',
      'gemini-pro-latest',
    ];

    // Thử lấy danh sách model thực tế được cấp phép cho key này
    final available = await listAvailableModels(apiKey);
    if (available.isNotEmpty) {
      for (final m in available) {
        if (!candidateModels.contains(m)) {
          if (m.contains('flash')) {
            candidateModels.insert(2, m);
          } else {
            candidateModels.add(m);
          }
        }
      }
    }

    DioException? lastError;
    Response? response;

    for (final model in candidateModels) {
      for (final version in ['v1beta', 'v1']) {
        try {
          final url =
              'https://generativelanguage.googleapis.com/$version/models/$model:generateContent?key=$apiKey';
          final res = await _dio.post(
            url,
            options: Options(headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            }),
            data: requestBody,
          );
          if (res.statusCode == 200 && res.data != null) {
            response = res;
            break; // Thành công
          }
        } on DioException catch (e) {
          lastError = e;
          final code = e.response?.statusCode;
          // Nếu lỗi 401 hoặc 403 (API Key sai hoặc chưa kích hoạt API), dừng ngay để báo lỗi chuẩn
          if (code == 401 || code == 403) {
            final msg = e.response?.data?['error']?['message'] ??
                'API Key không hợp lệ hoặc chưa kích hoạt Generative Language API.';
            throw Exception('Lỗi xác thực Google ($code): $msg');
          }
          // Nếu lỗi 404 hoặc 400 (model không khớp với version này), tiếp tục thử model tiếp theo
          if (code == 404 || code == 400) {
            continue;
          }
        }
      }
      if (response != null) break;
    }

    if (response == null || response.statusCode != 200) {
      if (lastError != null) {
        final msg = lastError.response?.data?['error']?['message'] ??
            lastError.message ??
            'Không thể kết nối đến máy chủ Gemini AI.';
        throw Exception('Lỗi Gemini API: $msg');
      }
      throw Exception('Không nhận được phản hồi hợp lệ từ Gemini AI.');
    }

    // 3. Phân tích kết quả JSON trả về
    final data = response.data;
    final candidates = data['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      throw Exception('Gemini AI không phân tích được nội dung ảnh.');
    }

    final content = candidates[0]['content'];
    final parts = content['parts'] as List?;
    if (parts == null || parts.isEmpty) {
      throw Exception('Dữ liệu phản hồi từ AI bị rỗng.');
    }

    final rawJsonText = parts[0]['text'] as String;
    return _parseGeminiJsonResponse(rawJsonText);
  }

  /// Chuẩn bị ảnh Base64 kích thước tối ưu cho AI Vision
  static Future<String> _prepareImageBase64(String path) async {
    final file = File(path);
    final bytes = await file.readAsBytes();

    try {
      img.Image? image = img.decodeImage(bytes);
      if (image != null) {
        image = img.bakeOrientation(image);
        // Resize chiều lớn nhất về tối đa 1600px để tải lên cực nhanh
        final maxDim = image.width > image.height ? image.width : image.height;
        if (maxDim > 1600) {
          final ratio = 1600 / maxDim;
          image = img.copyResize(
            image,
            width: (image.width * ratio).round(),
            height: (image.height * ratio).round(),
          );
        }
        final jpgBytes = img.encodeJpg(image, quality: 85);
        return base64Encode(jpgBytes);
      }
    } catch (_) {}

    return base64Encode(bytes);
  }

  /// Parse chuỗi JSON phản hồi từ Gemini
  static ReceiptScanResult _parseGeminiJsonResponse(String rawJson) {
    var cleaned = rawJson.trim();
    // Bỏ markdown ```json nếu có
    if (cleaned.startsWith('```json')) {
      cleaned = cleaned.substring(7);
    } else if (cleaned.startsWith('```')) {
      cleaned = cleaned.substring(3);
    }
    if (cleaned.endsWith('```')) {
      cleaned = cleaned.substring(0, cleaned.length - 3);
    }
    cleaned = cleaned.trim();

    final Map<String, dynamic> json = jsonDecode(cleaned);

    final storeName = json['store_name']?.toString();
    double? totalAmount;
    if (json['total_amount'] != null) {
      totalAmount = double.tryParse(json['total_amount'].toString());
    }

    DateTime? receiptDate;
    if (json['receipt_date'] != null) {
      receiptDate = DateTime.tryParse(json['receipt_date'].toString());
    }

    final lineItems = <ReceiptLineItem>[];
    final itemsJson = json['items'] as List?;
    if (itemsJson != null) {
      for (final it in itemsJson) {
        if (it is Map) {
          final name = it['name']?.toString() ?? 'Sản phẩm';
          final qtyVal = double.tryParse(it['quantity']?.toString() ?? '1') ?? 1.0;
          final unitVal = double.tryParse(it['unit_price']?.toString() ?? '0');
          final totalVal = double.tryParse(it['total_price']?.toString() ?? '0');

          final effectiveTotal = (totalVal != null && totalVal > 0)
              ? totalVal
              : ((unitVal ?? 0) * qtyVal);

          if (effectiveTotal > 0 && name.trim().isNotEmpty) {
            lineItems.add(
              ReceiptLineItem(
                name: name.trim(),
                quantity: qtyVal.round() > 0 ? qtyVal.round() : 1,
                unitPrice: unitVal,
                totalPrice: effectiveTotal,
              ),
            );
          }
        }
      }
    }

    return ReceiptScanResult(
      rawText: cleaned,
      storeName: storeName,
      receiptDate: receiptDate,
      totalAmount: totalAmount,
      lineItems: lineItems,
    );
  }
}
