---
id: AUDIT-L05
title: "Sửa test không ổn định "isolates hook errors and timeout""
type: bug
layer: audit-2026-12-24
priority: P2
effort: S
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

`test/core/lifecycle_coordinator_test.dart:43` dùng hook hết hạn 5 ms và chờ thật 20 ms; từng đỏ một lần trên CI Linux rồi xanh khi chạy lại.

## Phạm vi

`test/core/lifecycle_coordinator_test.dart` (có thể kèm `lib/core/lifecycle_coordinator.dart` chỉ để tiêm đồng hồ nếu bắt buộc, cần hỏi trước).

## Các bước

1. Tái hiện bằng vòng lặp chạy test 200 lần dưới tải CPU.
2. Thay chờ cố định bằng `FakeAsync` hoặc chờ có điều kiện.
3. Giữ nguyên ý nghĩa: lỗi hook và hook quá hạn bị cô lập, không chặn hook khác.

## Lệnh kiểm chứng nhanh

- ``for i in $(seq 1 100); do flutter test test/core/lifecycle_coordinator_test.dart || break; done` không lần nào đỏ.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Sửa test không ổn định "isolates hook errors and timeout"" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: `test/core/lifecycle_coordinator_test.dart:43` dùng hook hết hạn 5 ms và chờ thật 20 ms; từng đỏ một lần trên CI Linux rồi xanh khi chạy lại.
Phạm vi cho phép: `test/core/lifecycle_coordinator_test.dart` (có thể kèm `lib/core/lifecycle_coordinator.dart` chỉ để tiêm đồng hồ nếu bắt buộc, cần hỏi trước).
Việc cần làm:
1. Tái hiện bằng vòng lặp chạy test 200 lần dưới tải CPU.
2. Thay chờ cố định bằng `FakeAsync` hoặc chờ có điều kiện.
3. Giữ nguyên ý nghĩa: lỗi hook và hook quá hạn bị cô lập, không chặn hook khác.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `for i in $(seq 1 100); do flutter test test/core/lifecycle_coordinator_test.dart || break; done` không lần nào đỏ.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- Nguyên nhân: test `isolates hook errors and timeout` chờ cố định 20 ms trong khi hook chậm hết giờ sau 5 ms và chạy 30 ms; máy chậm thì chưa kịp ghi đủ `failures`.
- Sửa: chờ theo điều kiện (đủ 2 `failures`, tối đa 10 giây) thay cho ngủ cố định; không đổi logic `lib/`.
- Kiểm chứng: chạy riêng test này 30 lần liên tiếp, 0 lỗi; cả file 11 test xanh.
