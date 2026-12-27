---
id: AOS17-03
title: "Quét plugin native Android tìm mã không tương thích API 37"
type: enhance
layer: aos17-2026-12-27
priority: P1
effort: M
source: "doc/audit/aos17.MD, giai đoạn 0 và 1, bằng chứng ở audit_report/roy_casual_kit_20261224/evidence/aos17/"
---

## Bối cảnh

Mốc 08/2027 cấm sửa `static final` bằng reflection và đổi hành vi `System.load()`/`MessageQueue`. App mẫu có plugin native `audioplayers_android`, `flutter_local_notifications`, `share_plus`, `wakelock_plus`, `path_provider_android`, `shared_preferences_android`. Chưa quét mã nguồn plugin nên mục này là CHƯA XÁC MINH.

## Phạm vi

Chỉ đọc mã plugin trong pub cache và `example/pubspec.lock`; không sửa plugin.

## Các bước

1. Liệt kê plugin có thư mục `android/` từ `pubspec.lock`.
2. Quét `.java`/`.kt` của từng plugin tìm `setAccessible`, `Field.set`, `modifiers`, `System.load`, `mMessages`, `screenOrientation` trong manifest plugin.
3. Lập bảng plugin, phát hiện, mức rủi ro; plugin có phát hiện thì kiểm tra có bản mới hơn không.
4. Không sửa plugin; nếu cần nâng phiên bản, hỏi chủ dự án.

## Lệnh kiểm chứng nhanh

- Bảng quét có bằng chứng (lệnh grep và kết quả) cho mọi plugin native; `flutter pub outdated` đính kèm.

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Quét plugin native Android tìm mã không tương thích API 37" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: Mốc 08/2027 cấm sửa `static final` bằng reflection và đổi hành vi `System.load()`/`MessageQueue`. App mẫu có plugin native `audioplayers_android`, `flutter_local_notifications`, `share_plus`, `wakelock_plus`, `path_provider_android`, `shared_preferences_android`. Chưa quét mã nguồn plugin nên mục này là CHƯA XÁC MINH.
Phạm vi cho phép: Chỉ đọc mã plugin trong pub cache và `example/pubspec.lock`; không sửa plugin.
Việc cần làm:
1. Liệt kê plugin có thư mục `android/` từ `pubspec.lock`.
2. Quét `.java`/`.kt` của từng plugin tìm `setAccessible`, `Field.set`, `modifiers`, `System.load`, `mMessages`, `screenOrientation` trong manifest plugin.
3. Lập bảng plugin, phát hiện, mức rủi ro; plugin có phát hiện thì kiểm tra có bản mới hơn không.
4. Không sửa plugin; nếu cần nâng phiên bản, hỏi chủ dự án.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: Bảng quét có bằng chứng (lệnh grep và kết quả) cho mọi plugin native; `flutter pub outdated` đính kèm.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- Quét 9 plugin có mã Android trong `example/pubspec.lock` (116 gói, đối chiếu pub cache): `app_links 6.4.1`, `audioplayers_android 5.2.1`, `flutter_local_notifications 22.3.3`, `flutter_native_splash 2.4.7`, `package_info_plus 10.2.2`, `path_provider_android 2.2.23`, `share_plus 13.3.1`, `shared_preferences_android 2.4.23`, `wakelock_plus 1.7.0`. Gói gốc không có thư mục `android/`.
- Mẫu tìm trong 74 file Java/Kotlin/XML (10.518 dòng): `setAccessible`/`getDeclaredField`/`Field.set`/`.modifiers`/`VarHandle`/`Unsafe`, `System.load(Library)`, `mMessages`/`MessageQueue`, `screenOrientation`/`resizeableActivity`/`setRequestedOrientation`, `Class.forName`, mạng nội bộ (`NsdManager`, `ServerSocket`), SMS, Bluetooth RFCOMM. **Không có phát hiện nào ở cả 9 plugin.** Đối chứng dương (bộ quét đọc được 107 khai báo lớp, 126 `Handler`, 272 `Intent`) và mẫu cấy giả đều bị bắt, nên kết quả "không có" là có giá trị.
- Kiểm riêng bẫy Gson/R8 của `flutter_local_notifications` (lưu thông báo đã lên lịch bằng Gson theo tên trường): lớp `NotificationDetails` có `@Keep` trong mã plugin và `-keep @androidx.annotation.Keep class * {*;}` giữ cả 188 thành viên với tên gốc (`seeds.txt`, bản build release 2026-12-27 14:51). Bẫy này không áp dụng.
- Phiên bản mới hơn (`flutter pub outdated`): `flutter_local_notifications` 23.2.0, `audioplayers` 6.8.1, `wakelock_plus` 1.8.2, `app_links` 7.2.2. Không nâng vì không có phát hiện cần sửa.
- Giới hạn trung thực: quét tĩnh chỉ trên mã nguồn Java/Kotlin của plugin. KHÔNG quét thư viện bắc cầu dạng AAR (Gson, kotlinx.coroutines, androidx...) và không chạy trên Android 17 thật, nên "tương thích" chưa được chứng minh bằng chạy máy. Thông báo, âm thanh, wakelock vẫn CHƯA XÁC MINH trên máy thật.
- Bằng chứng: `audit_report/.../evidence/aos17/native_plugin_scan.json`, `gson_notificationdetails_seeds.txt`, `pub_outdated_example.txt`.

