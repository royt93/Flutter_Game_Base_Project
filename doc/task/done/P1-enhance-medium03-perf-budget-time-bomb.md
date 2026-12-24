---
id: AUDIT-M03
title: "Gỡ bom hẹn giờ của cổng ngân sách hiệu năng"
type: enhance
layer: audit-2026-12-24
priority: P1
effort: M
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

`tool/performance_budget_policy.json:21` (`maxAgeMs` 30 ngày) cộng với hai test trong `test/tool/performance_budget_check_test.dart` dùng baseline thật và `DateTime.now()` (`tool/performance_budget_check.dart:247,273`) làm `flutter test` đỏ vào ngày thứ 31 dù không đổi mã. Số đo mới nhất (50073 ms, TECNO KJ7) không so sánh được với cũ (32952 ms, S24U).

## Phạm vi

`tool/performance_budget_*`, `test/tool/performance_budget_check_test.dart`, `docs/qa/device_matrix.md`.

## Các bước

1. Test dùng baseline cố định và tiêm `nowMs`, không đọc baseline thật.
2. Thêm cảnh báo sớm (còn dưới 7 ngày) trong `check`.
3. Ghi tên máy đo vào baseline để cảnh báo khi đo khác máy.
4. Hỏi chủ dự án về chính sách: giữ `maxAgeMs` 30 ngày hay đổi.

## Lệnh kiểm chứng nhanh

- ``flutter test test/tool/performance_budget_check_test.dart` xanh với đồng hồ giả +60 ngày; `dart run tool/performance_budget_check.dart check` in cảnh báo sớm.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Gỡ bom hẹn giờ của cổng ngân sách hiệu năng" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: `tool/performance_budget_policy.json:21` (`maxAgeMs` 30 ngày) cộng với hai test trong `test/tool/performance_budget_check_test.dart` dùng baseline thật và `DateTime.now()` (`tool/performance_budget_check.dart:247,273`) làm `flutter test` đỏ vào ngày thứ 31 dù không đổi mã. Số đo mới nhất (50073 ms, TECNO KJ7) không so sánh được với cũ (32952 ms, S24U).
Phạm vi cho phép: `tool/performance_budget_*`, `test/tool/performance_budget_check_test.dart`, `docs/qa/device_matrix.md`.
Việc cần làm:
1. Test dùng baseline cố định và tiêm `nowMs`, không đọc baseline thật.
2. Thêm cảnh báo sớm (còn dưới 7 ngày) trong `check`.
3. Ghi tên máy đo vào baseline để cảnh báo khi đo khác máy.
4. Hỏi chủ dự án về chính sách: giữ `maxAgeMs` 30 ngày hay đổi.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `flutter test test/tool/performance_budget_check_test.dart` xanh với đồng hồ giả +60 ngày; `dart run tool/performance_budget_check.dart check` in cảnh báo sớm.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- Chủ dự án chọn: giữ `maxAgeMs` 30 ngày, chỉ thêm cảnh báo sớm (không đổi chính sách).
- `tool/performance_budget_check.dart`: thêm `--nowMs=<epoch ms>` (không phải số → exit 64); hai test chạy trên policy/baseline thật nay dùng đồng hồ cố định (ngày ghi số đo + 1 ngày) nên không còn đỏ vào ngày thứ 31.
- Cảnh báo sớm: `expiryWarnings` in `warning:` khi còn dưới 7 ngày (đúng 7 ngày thì chưa cảnh báo; đã quá hạn thì cổng tự đỏ, không cảnh báo thêm).
- Tên máy: `PerformanceBudgetMetric.deviceLabel` (tuỳ chọn, null khi không rõ), `snapshot --device` ghi `ro.product.model` qua adb; `deviceChangeWarnings` cảnh báo khi đo trên máy khác baseline. Baseline hiện tại chưa có nhãn (lần đo kế tiếp sẽ ghi), nên chưa so sánh được.
- Test: +10 test (đồng hồ giả +60 ngày → `staleMeasurement`; +25 ngày → pass kèm cảnh báo; ranh giới 7 ngày; trùng tên metric; nhãn máy qua JSON). Kiểm tra đột biến 6 điểm: lúc đầu 1 sống sót (so khớp tên metric), đã thêm test và giết được cả 6.
- API: thêm tham số tuỳ chọn vào constructor nên `tool/api_snapshot.json` đã sinh lại; CHANGELOG Unreleased đã ghi.
