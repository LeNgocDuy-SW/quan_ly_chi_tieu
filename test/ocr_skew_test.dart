import 'dart:math';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('test projected Y with skew angle', () {
    // Giả sử hóa đơn bị nghiêng 3 độ
    const angleRad = 3.0 * pi / 180.0;
    final tanAngle = tan(angleRad);

    // Điểm đầu bên trái của dòng: x=100, y=500
    const xLeft = 100.0;
    const yLeft = 500.0;

    // Điểm cuối bên phải của dòng: x=900, y bị xê dịch do nghiêng
    const xRight = 900.0;
    final yRight = yLeft + (xRight - xLeft) * tanAngle; // ~541.9px

    // Tính toạ độ Y hiệu dụng đã bù góc nghiêng:
    // y_eff = y - x * tan(angle)
    final yEffLeft = yLeft - xLeft * tanAngle;
    final yEffRight = yRight - xRight * tanAngle;

    // Sai lệch sau khi bù:
    expect((yEffLeft - yEffRight).abs() < 0.001, true);
  });
}
