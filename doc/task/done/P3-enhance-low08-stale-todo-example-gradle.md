---
id: AUDIT-L08
title: "Xoá chú thích TODO lỗi thời trong build.gradle.kts của app mẫu"
type: enhance
layer: audit-2026-12-24
priority: P3
effort: S
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

`example/android/app/build.gradle.kts:35` còn "TODO: Specify your own unique Application ID" trong khi `applicationId` đã đặt.

## Phạm vi

`example/android/app/build.gradle.kts` (chỉ chú thích).

## Các bước

1. Xoá dòng chú thích.
2. Build debug xác nhận không đổi hành vi.

## Lệnh kiểm chứng nhanh

- ``cd example && flutter build apk --debug` thành công; `git diff` chỉ gồm một dòng chú thích.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Xoá chú thích TODO lỗi thời trong build.gradle.kts của app mẫu" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: `example/android/app/build.gradle.kts:35` còn "TODO: Specify your own unique Application ID" trong khi `applicationId` đã đặt.
Phạm vi cho phép: `example/android/app/build.gradle.kts` (chỉ chú thích).
Việc cần làm:
1. Xoá dòng chú thích.
2. Build debug xác nhận không đổi hành vi.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `cd example && flutter build apk --debug` thành công; `git diff` chỉ gồm một dòng chú thích.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- Đã xoá đúng một dòng chú thích TODO ở `example/android/app/build.gradle.kts` (`applicationId` đã đặt `com.galaxyjoy.roycasualkit`).
- `git diff` chỉ gồm dòng đó; `cd example && flutter build apk --debug` thành công. Không có test mới vì chỉ đổi chú thích (không có hành vi để kiểm).
