import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('test image package methods', () {
    final image = img.Image(width: 100, height: 100);
    img.fill(image, color: img.ColorRgb8(200, 200, 200));
    final oriented = img.bakeOrientation(image);
    final resized = img.copyResize(oriented, width: 50, height: 50);
    final gray = img.grayscale(resized);
    final contrasted = img.contrast(gray, contrast: 130);
    final jpg = img.encodeJpg(contrasted, quality: 90);
    expect(jpg.isNotEmpty, true);
  });
}
