---
id: AUDIT-M02
title: "Bỏ quyền AD_ID và INTERNET thừa khỏi manifest release của app mẫu"
type: bug
layer: audit-2026-12-24
priority: P1
effort: S
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

`example/android/app/src/main/AndroidManifest.xml:6,8` khai báo `INTERNET` và `com.google.android.gms.permission.AD_ID`, nhưng gói không có SDK quảng cáo và `lib/` không gọi mạng. Google Play suy ra app dùng Advertising ID.

## Phạm vi

`example/android/app/src/main/AndroidManifest.xml` (giữ `INTERNET` ở manifest debug/profile).

## Các bước

1. Viết kiểm tra (script hoặc test) đọc manifest main và khẳng định không có hai quyền này.
2. Xoá hai dòng khỏi manifest main.
3. Build release và đọc quyền bằng `aapt dump permissions`.
4. Cập nhật CHANGELOG nếu thay đổi hành vi của app mẫu.

## Lệnh kiểm chứng nhanh

- ``cd example && flutter build apk --release && aapt dump permissions build/app/outputs/flutter-apk/app-release.apk` không có `AD_ID`, `INTERNET`; `flutter test` example xanh.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Bỏ quyền AD_ID và INTERNET thừa khỏi manifest release của app mẫu" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: `example/android/app/src/main/AndroidManifest.xml:6,8` khai báo `INTERNET` và `com.google.android.gms.permission.AD_ID`, nhưng gói không có SDK quảng cáo và `lib/` không gọi mạng. Google Play suy ra app dùng Advertising ID.
Phạm vi cho phép: `example/android/app/src/main/AndroidManifest.xml` (giữ `INTERNET` ở manifest debug/profile).
Việc cần làm:
1. Viết kiểm tra (script hoặc test) đọc manifest main và khẳng định không có hai quyền này.
2. Xoá hai dòng khỏi manifest main.
3. Build release và đọc quyền bằng `aapt dump permissions`.
4. Cập nhật CHANGELOG nếu thay đổi hành vi của app mẫu.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `cd example && flutter build apk --release && aapt dump permissions build/app/outputs/flutter-apk/app-release.apk` không có `AD_ID`, `INTERNET`; `flutter test` example xanh.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- Đã xoá `INTERNET` và `com.google.android.gms.permission.AD_ID` khỏi `example/android/app/src/main/AndroidManifest.xml` (manifest debug/profile vẫn giữ `INTERNET` cho hot reload).
- Test mới `test/tool/example_manifest_permissions_test.dart` (3 test) khẳng định manifest main không có hai quyền này; đã thấy đỏ trước khi sửa.
- Build `flutter build apk --release` thành công; `aapt dump permissions` trên APK release chỉ còn VIBRATE, RECEIVE_BOOT_COMPLETED, POST_NOTIFICATIONS, ACCESS_NETWORK_STATE. Bằng chứng: `audit_report/.../evidence/medium02_release_permissions.txt`.
- Lưu ý: lần build đầu lỗi do dùng `--no-pub` (registrant cũ); build lại có pub get thì qua.
- Không cần CHANGELOG (chỉ app mẫu, không đổi API gói).
