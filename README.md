# StudyNow

Ứng dụng quản lý lịch học, thói quen và Pomodoro được chuyển sang Flutter/Dart.

## Chạy ứng dụng

Yêu cầu:
- Flutter 3.50 trở lên
- Android SDK
- Thiết bị Android hoặc emulator

```powershell
flutter pub get
flutter run
```

## Cấu trúc

- `lib/main.dart`: giao diện và dữ liệu ứng dụng
- `android/`: dự án Android được Flutter tạo
- `legacy_android/`: mã Android Compose gốc được giữ lại để tham chiếu

Phiên bản Flutter hỗ trợ đăng nhập Google/Firebase, lưu lịch học, lịch thi, thói quen và cấu hình bằng SharedPreferences, cùng chuông thông báo nhắc lịch trên Android. Bản Android gốc được giữ trong `legacy_android/` để tham chiếu.
