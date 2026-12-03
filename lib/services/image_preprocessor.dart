import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class PreprocessParams {
  final String inputPath;
  final String outputPath;
  final int maxDimension;
  final bool enhanceContrast;
  final bool toGrayscale;

  PreprocessParams({
    required this.inputPath,
    required this.outputPath,
    this.maxDimension = 1800,
    this.enhanceContrast = true,
    this.toGrayscale = true,
  });
}

class ImagePreprocessor {
  /// Tiền xử lý ảnh phục vụ cho ML Kit OCR:
  /// 1. Sửa góc xoay theo EXIF (tránh hóa đơn bị chụp lộn ngược/nghiêng).
  /// 2. Chuẩn hóa kích thước về mức tối ưu (maxDimension ~1800px) giúp tăng tốc độ và tránh tràn RAM.
  /// 3. Chuyển sang Grayscale và tăng tương phản để làm nổi bật nét mực in nhiệt bị mờ.
  static Future<File> preprocessForOcr(
    String imagePath, {
    int maxDimension = 1800,
    bool enhanceContrast = true,
    bool toGrayscale = true,
  }) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final outputPath =
          '${tempDir.path}/ocr_prep_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final params = PreprocessParams(
        inputPath: imagePath,
        outputPath: outputPath,
        maxDimension: maxDimension,
        enhanceContrast: enhanceContrast,
        toGrayscale: toGrayscale,
      );

      // Chạy xử lý trong Isolate (compute) để không làm đơ giao diện người dùng
      final processedPath = await compute(_runPreprocess, params);
      return File(processedPath);
    } catch (e) {
      debugPrint('Lỗi tiền xử lý ảnh, fallback sang ảnh gốc: $e');
      return File(imagePath);
    }
  }

  /// Hàm chạy trong background isolate
  static String _runPreprocess(PreprocessParams params) {
    final file = File(params.inputPath);
    if (!file.existsSync()) return params.inputPath;

    final bytes = file.readAsBytesSync();
    img.Image? image = img.decodeImage(bytes);
    if (image == null) return params.inputPath;

    // 1. Sửa góc xoay EXIF
    image = img.bakeOrientation(image);

    // 2. Resize chuẩn hóa tỉ lệ (giữ nguyên độ nét, tránh ảnh 48MP quá nặng)
    final width = image.width;
    final height = image.height;
    final maxDim = width > height ? width : height;

    if (maxDim > params.maxDimension) {
      final ratio = params.maxDimension / maxDim;
      final targetWidth = (width * ratio).round();
      final targetHeight = (height * ratio).round();
      image = img.copyResize(
        image,
        width: targetWidth,
        height: targetHeight,
        interpolation: img.Interpolation.linear,
      );
    }

    // 3. Tăng cường độ rõ nét cho giấy in nhiệt / chữ mờ
    if (params.toGrayscale) {
      image = img.grayscale(image);
    }

    if (params.enhanceContrast) {
      // Tăng tương phản ~25% giúp phân tách chữ đen và nền giấy trắng ngà
      image = img.contrast(image, contrast: 125);
    }

    // Ghi ra file ảnh tạm thời chất lượng cao (90%)
    final encoded = img.encodeJpg(image, quality: 90);
    final outFile = File(params.outputPath);
    outFile.writeAsBytesSync(encoded);

    return outFile.path;
  }

  /// Dọn dẹp các file ảnh tạm thời đã tạo trong quá trình scan
  static Future<void> cleanupTempFiles() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final files = tempDir.listSync();
      for (final f in files) {
        if (f is File && f.path.contains('ocr_prep_')) {
          try {
            f.deleteSync();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }
}
