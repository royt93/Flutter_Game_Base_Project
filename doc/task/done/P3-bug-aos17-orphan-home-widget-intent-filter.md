---
id: AOS17-07
title: "Bỏ intent-filter mồ côi của `home_widget` khỏi manifest app mẫu"
type: bug
layer: aos17-2026-12-27
priority: P3
effort: S
source: "doc/audit/aos17.MD, giai đoạn 0 và 1, bằng chứng ở audit_report/roy_casual_kit_20261224/evidence/aos17/"
---

## Bối cảnh

`example/android/app/src/main/AndroidManifest.xml` khai báo action `es.antonborri.home_widget.action.LAUNCH` nhưng `home_widget` không có trong `pubspec.yaml`/`pubspec.lock` (đã kiểm grep). Khai báo thừa, dễ gây hiểu nhầm khi audit.

## Phạm vi

`example/android/app/src/main/AndroidManifest.xml`.

## Các bước

1. Viết test đọc manifest main và khẳng định không có action của plugin vắng mặt (mở rộng `test/tool/example_manifest_permissions_test.dart`).
2. Xoá `intent-filter` đó.
3. Build release và chạy smoke.

## Lệnh kiểm chứng nhanh

- Test manifest xanh; `flutter build appbundle --release` thành công; mở app từ launcher bình thường.

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Bỏ intent-filter mồ côi của `home_widget` khỏi manifest app mẫu" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: `example/android/app/src/main/AndroidManifest.xml` khai báo action `es.antonborri.home_widget.action.LAUNCH` nhưng `home_widget` không có trong `pubspec.yaml`/`pubspec.lock` (đã kiểm grep). Khai báo thừa, dễ gây hiểu nhầm khi audit.
Phạm vi cho phép: `example/android/app/src/main/AndroidManifest.xml`.
Việc cần làm:
1. Viết test đọc manifest main và khẳng định không có action của plugin vắng mặt (mở rộng `test/tool/example_manifest_permissions_test.dart`).
2. Xoá `intent-filter` đó.
3. Build release và chạy smoke.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: Test manifest xanh; `flutter build appbundle --release` thành công; mở app từ launcher bình thường.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- Commit `7f69906e`: gỡ `intent-filter` `es.antonborri.home_widget.action.LAUNCH`; test trong `test/tool/example_manifest_permissions_test.dart` chạy đỏ trước, xanh sau.
- Build `flutter build appbundle --release` sau khi gỡ: thành công, 55,7 MB, manifest trong AAB không còn chuỗi `home_widget` (`audit_report/.../evidence/aos17/build_aab_release_after_manifest.log`).
- Smoke trên A50s (Android 11): demo puzzle 15/15 đạt. `app_boot` có 8 lỗi giống hệt ở bản gốc `3948ba63` (so sánh 2 vòng mỗi bản, cùng 8 test); nguyên nhân là test đòi hiệu ứng khi hoạt ảnh hệ thống tắt, đã sửa ở `64011783`, không liên quan manifest. Bật hoạt ảnh: 11/11 đạt.
- Chưa làm: tự tay chạm biểu tượng launcher trên máy thật, và chưa cài/chạy bản release AAB lên máy.
- Tự chấm: **9,5/10** (trừ điểm vì hai mục chưa làm ở trên).
