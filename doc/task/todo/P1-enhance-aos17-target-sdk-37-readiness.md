---
id: AOS17-02
title: "Chuẩn bị nâng compileSdk/targetSdk lên 37 cho mốc 08/2027"
type: enhance
layer: aos17-2026-12-27
priority: P1
effort: M
source: "doc/audit/aos17.MD, giai đoạn 0 và 1, bằng chứng ở audit_report/roy_casual_kit_20261224/evidence/aos17/"
---

## Bối cảnh

App mẫu dùng `compileSdk 36`, `targetSdk 36` lấy từ mặc định Flutter 3.41.9 (`FlutterExtension.kt`). Thử đặt `compileSdk = 37` thất bại: `Failed to find Platform SDK with path: platforms;android-37`, vì máy chỉ có platform `android-37.2` (API 37.2, ExtensionLevel 24). Thí nghiệm đã hoàn tác, bằng chứng ở `audit_report/.../evidence/aos17/compileSdk37_try1.log`.

## Cập nhật 2026-12-27 (sau thử nghiệm)

- Bảng của Google ([about-agp](https://developer.android.com/build/releases/about-agp)): API 37.0 cần AGP tối thiểu **9.1.1** (Gradle 9.3.1), API 37.1 cần 9.3.1, API 37.2 cần **9.4.0** (Gradle 9.6.0). API 36.1 cần 8.13.0.
- Flutter 3.41.9 chỉ biết AGP tới 9.0 và Gradle tới 9.1.0 (`flutter_tools/lib/src/android/gradle_utils.dart`: `maxKnownAgpVersion`, `maxKnownAndSupportedGradleVersion`), thấp hơn mức cần. Chủ dự án không muốn đổi phiên bản Flutter, nên chưa nâng được đúng chuẩn.
- Đã thử AGP 8.12.1 + Gradle 8.14 + `compileSdk { version = release(37) { minorApiLevel = 2 } }`: build debug và release thành công, 829 test example đạt, `targetSdk` giữ 36. Nhưng AGP 8.12.1 NẰM NGOÀI dải Google hỗ trợ cho API 37, và smoke trên TECNO có 2 test lỗi chưa rõ nguyên nhân (`word chain: Found: 1` và `FEAT-42 reward pipeline double callback`; lượt so sánh với AGP cũ chưa hoàn thành vì thư mục `.dart_tool` biến mất giữa chừng). Log ở `audit_report/.../evidence/aos17/`.
- Quyết định của chủ dự án (2026-12-27): **giữ AGP 8.9.1 + `compileSdk 36`**, hoàn tác thử nghiệm, chờ Flutter hỗ trợ AGP 9.x. Không commit thay đổi build nào.
- Việc còn lại khi Flutter hỗ trợ: dùng AGP ≥ 9.1.1 (hoặc ≥ 9.4.0 cho API 37.2), chạy lại 2 test lỗi ở trên cả hai phía để biết có phải test không ổn định.

## Phạm vi

`example/android/app/build.gradle.kts`, `settings.gradle.kts`, wrapper Gradle. Không đụng mã Dart.

## Các bước

1. Hỏi chủ dự án (AskUserQuestion): cài platform `android-37` hay đặt `compileSdk = 37 (minorApiLevel 2)` theo cú pháp AGP mới, và có chấp nhận nâng AGP/Gradle không.
2. Tách hai đợt: nâng `compileSdk` trước, build và test; nâng `targetSdk` làm đợt riêng.
3. Sau khi nâng compileSdk: chạy `flutter build appbundle --release` và toàn bộ test.
4. Khi nâng targetSdk: xem lại mục khoá hướng màn hình và quyền mạng nội bộ (AOS17-04).

## Lệnh kiểm chứng nhanh

- `cd example && flutter build appbundle --release` thành công với `compileSdk` mới; `flutter test` example xanh.

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Chuẩn bị nâng compileSdk/targetSdk lên 37 cho mốc 08/2027" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: App mẫu dùng `compileSdk 36`, `targetSdk 36` lấy từ mặc định Flutter 3.41.9 (`FlutterExtension.kt`). Thử đặt `compileSdk = 37` thất bại: `Failed to find Platform SDK with path: platforms;android-37`, vì máy chỉ có platform `android-37.2` (API 37.2, ExtensionLevel 24). Thí nghiệm đã hoàn tác, bằng chứng ở `audit_report/.../evidence/aos17/compileSdk37_try1.log`.
Phạm vi cho phép: `example/android/app/build.gradle.kts`, `settings.gradle.kts`, wrapper Gradle. Không đụng mã Dart.
Việc cần làm:
1. Hỏi chủ dự án (AskUserQuestion): cài platform `android-37` hay đặt `compileSdk = 37 (minorApiLevel 2)` theo cú pháp AGP mới, và có chấp nhận nâng AGP/Gradle không.
2. Tách hai đợt: nâng `compileSdk` trước, build và test; nâng `targetSdk` làm đợt riêng.
3. Sau khi nâng compileSdk: chạy `flutter build appbundle --release` và toàn bộ test.
4. Khi nâng targetSdk: xem lại mục khoá hướng màn hình và quyền mạng nội bộ (AOS17-04).
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `cd example && flutter build appbundle --release` thành công với `compileSdk` mới; `flutter test` example xanh.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.
