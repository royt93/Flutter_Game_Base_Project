---
id: AOS17-05
title: "Giảm bộ nhớ ảnh Flutter: cacheWidth/cacheHeight và asset thô"
type: enhance
layer: aos17-2026-12-27
priority: P2
effort: M
source: "doc/audit/aos17.MD, giai đoạn 0 và 1, bằng chứng ở audit_report/roy_casual_kit_20261224/evidence/aos17/"
---

## Bối cảnh

Giai đoạn 3 của prompt aos17: tìm thấy dọn `imageCache` khi app xuống nền ở `lib/core/lifecycle_coordinator.dart:102-103`, nhưng không thấy `cacheWidth`/`cacheHeight` trong `lib/` và `example/lib`. Chưa đo kích thước asset ảnh thô và nạp texture của Flame/sprite arena.

## Phạm vi

`example/assets`, `example/lib/game/`, widget có `Image`.

## Các bước

1. Liệt kê mọi `Image.asset`/`Image.network` và sprite Flame, kích thước file và kích thước hiển thị.
2. Đo bộ nhớ ảnh trên Pixel (Android 17) trước và sau khi đặt `cacheWidth`/`cacheHeight`.
3. Chỉ sửa chỗ có lợi đo được; ghi số liệu.

## Lệnh kiểm chứng nhanh

- Có số RSS/`imageCache.currentSizeBytes` trước và sau cho ít nhất một màn nặng ảnh.

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Giảm bộ nhớ ảnh Flutter: cacheWidth/cacheHeight và asset thô" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: Giai đoạn 3 của prompt aos17: tìm thấy dọn `imageCache` khi app xuống nền ở `lib/core/lifecycle_coordinator.dart:102-103`, nhưng không thấy `cacheWidth`/`cacheHeight` trong `lib/` và `example/lib`. Chưa đo kích thước asset ảnh thô và nạp texture của Flame/sprite arena.
Phạm vi cho phép: `example/assets`, `example/lib/game/`, widget có `Image`.
Việc cần làm:
1. Liệt kê mọi `Image.asset`/`Image.network` và sprite Flame, kích thước file và kích thước hiển thị.
2. Đo bộ nhớ ảnh trên Pixel (Android 17) trước và sau khi đặt `cacheWidth`/`cacheHeight`.
3. Chỉ sửa chỗ có lợi đo được; ghi số liệu.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: Có số RSS/`imageCache.currentSizeBytes` trước và sau cho ít nhất một màn nặng ảnh.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.
