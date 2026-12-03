# Quản lý chi tiêu chung cho phòng trọ

Ứng dụng Flutter hỗ trợ các thành viên cùng phòng ghi chép khoản mua sắm, quản lý hóa đơn sinh hoạt và tổng hợp số tiền mỗi người cần đóng hoặc nhận lại theo tháng.

Dự án có tích hợp Gemini API để trích xuất thông tin từ ảnh hóa đơn, giúp giảm thao tác nhập từng mặt hàng. Người dùng có thể kiểm tra và chỉnh sửa kết quả trước khi lưu.

**Trạng thái:** Đang phát triển. Hướng dẫn hiện tập trung vào Android; các luồng xác thực và cấu hình dịch vụ cần được hoàn thiện trước khi triển khai chính thức.

## Tính năng

- **Quản lý phòng:** tạo phòng, tham gia qua mã mời và xem các thành viên.
- **Quản lý khoản mua sắm:** thêm, sửa, xóa khoản chi; chọn các thành viên cùng chia tiền và lọc dữ liệu theo tháng, năm.
- **Hóa đơn sinh hoạt:** ghi nhận tiền phòng, điện, nước, Wi-Fi, gửi xe và các chi phí khác theo tháng.
- **Tổng hợp và quyết toán:** tổng hợp hóa đơn, khoản mua sắm và phần đóng góp để tính số dư cần nhận hoặc cần trả của từng thành viên.
- **Quét hóa đơn bằng AI:** chọn ảnh, trích xuất thông tin cửa hàng, ngày, mặt hàng, số lượng và giá tiền bằng Gemini API; chỉnh sửa và chọn mặt hàng trước khi lưu.
- **Chia sẻ bảng quyết toán:** xuất bảng tổng hợp dưới dạng ảnh để chia sẻ.
- **Công việc chung:** tạo công việc và quản lý thứ tự luân phiên giữa các thành viên.

## Công nghệ

| Thành phần | Công nghệ và mục đích |
| --- | --- |
| Ứng dụng | Flutter, Dart |
| Quản lý trạng thái | Provider, ChangeNotifier |
| Dữ liệu | Firebase Core, Cloud Firestore |
| Tài khoản | Tích hợp Supabase Auth và hồ sơ người dùng trên Firestore; luồng hiện còn trong giai đoạn thử nghiệm |
| Nhận dạng hóa đơn | Gemini API, Dio, Image Picker |
| Lưu thiết lập cục bộ | SharedPreferences |
| Chia sẻ kết quả | Screenshot, Share Plus |

Các luồng quản lý phòng, khoản chi và hóa đơn trong ứng dụng Flutter hiện đọc/ghi trực tiếp vào Cloud Firestore. Thư mục `backend/` chứa mã FastAPI riêng; không cần khởi động backend này để sử dụng các luồng Firestore nói trên.

## Cấu trúc dự án

```text
lib/
  main.dart             Khởi tạo Firebase, Supabase và các provider
  models/               Mô hình người dùng, khoản chi, hóa đơn và thông báo
  providers/            Trạng thái ứng dụng và thao tác với dữ liệu
  screens/              Các màn hình tài khoản, phòng, chi tiêu và quét hóa đơn
  services/             Truy cập dữ liệu, tích hợp Gemini và các dịch vụ hỗ trợ
  theme/                Màu sắc và giao diện
assets/                 Tài nguyên ứng dụng
test/                   Các kiểm thử hiện có
backend/                Mã FastAPI riêng
```

## Yêu cầu môi trường

- Flutter SDK đi kèm Dart đáp ứng ràng buộc `^3.12.2` trong [pubspec.yaml](pubspec.yaml).
- Android SDK và một thiết bị Android hoặc trình giả lập.
- Dự án Firebase có Cloud Firestore và cấu hình ứng dụng Android tương ứng.
- Dự án Supabase cho phần tích hợp tài khoản.
- Gemini API key hợp lệ nếu sử dụng tính năng quét hóa đơn. Các chức năng nhập chi tiêu thủ công có thể dùng mà chưa cấu hình Gemini.

## Cài đặt và chạy

### 1. Cài các gói phụ thuộc

Mở terminal tại thư mục gốc dự án:

```bash
flutter doctor
flutter pub get
```

### 2. Cấu hình Firebase và Firestore

Ứng dụng khởi tạo Firebase bằng `DefaultFirebaseOptions.currentPlatform` trong [lib/main.dart](lib/main.dart).

Khi sử dụng dự án Firebase của riêng bạn:

1. Đăng ký ứng dụng Android và đồng bộ cấu hình trong `lib/firebase_options.dart` cùng `android/app/google-services.json`.
2. Bật Cloud Firestore và thiết lập quyền truy cập phù hợp với dữ liệu của ứng dụng.
3. Kiểm tra các collection đang được sử dụng: `users`, `rooms`, `purchases`, `bills`, `chores`, `notifications` và `app_config`.

Các thao tác trong ứng dụng tạo dữ liệu theo luồng tương ứng. Repository hiện chưa có bộ Firestore Rules và dữ liệu mẫu được tài liệu hóa để thiết lập tự động.

### 3. Cấu hình Supabase

Trong [lib/main.dart](lib/main.dart), cập nhật hai tham số `url` và `anonKey` của `Supabase.initialize` bằng cấu hình dự án Supabase của bạn.

Luồng tài khoản có tích hợp Supabase Auth và lưu hồ sơ trên Firestore. Phần này cần được cấu hình và kiểm tra đồng bộ giữa hai dịch vụ.

### 4. Chạy trên thiết bị

```bash
flutter devices
flutter run -d <device-id>
```

Thay `<device-id>` bằng mã thiết bị được liệt kê từ `flutter devices`.

### 5. Cấu hình quét hóa đơn

1. Mở màn hình quét hóa đơn từ phần quản lý khoản mua sắm.
2. Mở hộp thoại cấu hình Gemini API key và nhập key của bạn.
3. Kiểm tra kết nối, lưu cấu hình rồi chọn ảnh hóa đơn để nhận dạng.
4. Kiểm tra lại tên hàng, số lượng và giá tiền; chỉnh sửa nếu cần, chọn các mặt hàng muốn thêm rồi lưu khoản chi.

API key hiện được lưu cục bộ bằng SharedPreferences trong [GeminiReceiptService](lib/services/gemini_receipt_service.dart). Luồng này chưa sử dụng file `.env` hoặc `--dart-define`. Khả năng nhận dạng phụ thuộc vào kết nối mạng, quyền truy cập API và chất lượng ảnh đầu vào.

## Kiểm tra mã nguồn

```bash
flutter analyze
flutter test test/ocr_service_test.dart
flutter test test/gemini_service_test.dart
```

Các kiểm thử trên tập trung vào xử lý dữ liệu hóa đơn và trường hợp Gemini API key rỗng. Những kiểm thử khác nằm trong [test/](test/).

`test/widget_test.dart` vẫn là kiểm thử bộ đếm mặc định của Flutter và cần được cập nhật để phản ánh giao diện hiện tại.

## Đóng gói Android

```bash
flutter build apk --release
```

Sau khi build thành công, xem đường dẫn tệp APK trong kết quả do Flutter thông báo. Cấu hình ký và phát hành cần được chuẩn bị riêng khi phân phối ứng dụng.

## Giới hạn hiện tại

- Dự án đang phát triển; các chức năng và luồng sử dụng cần tiếp tục được kiểm thử trên thiết bị thực tế.
- Luồng đăng ký hiện còn lưu trường mật khẩu vào Firestore. Cần hoàn thiện cơ chế xác thực trước khi sử dụng tài khoản hoặc dữ liệu thật.
- Thông tin kết nối Firebase và Supabase còn phụ thuộc cấu hình trong mã nguồn; chưa có quy trình thiết lập môi trường tự động.
- Kết quả trích xuất hóa đơn cần được người dùng kiểm tra trước khi lưu; dự án chưa có số liệu đánh giá độ chính xác.
- Các nền tảng ngoài Android cần được kiểm thử và hoàn thiện riêng.
