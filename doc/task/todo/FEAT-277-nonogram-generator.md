---
id: FEAT-277
title: "Bộ sinh nonogram theo seed chỉ giữ tranh giải được bằng suy luận từng dòng"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Owner chọn ý tưởng 2026-12-23"
---

## Hiện trạng đã kiểm

`NonogramClues`, `NonogramSolver` và `NonogramChecker` đã có từ FEAT-273. Chưa có bộ sinh tranh.

## Phạm vi đề xuất

- `NonogramGenerator.generate({width, height, seed, density, maxAttempts})` trả `SdkResult` với tranh, gợi ý và số lần thử.
- Sinh tranh ngẫu nhiên có seed, chỉ nhận tranh mà `NonogramSolver` trả `solved`; tranh `stuck` hoặc nhiều lời giải bị loại.
- Cạnh 5..30, mật độ 0.2..0.8, `maxAttempts` có trần; hết lần thử là validation/failure rõ, không dùng vòng lặp vô hạn.
- Cùng seed cho cùng kết quả; không đảm bảo tranh đẹp hay nhận ra được hình, chỉ đảm bảo giải được bằng suy luận từng dòng.
- Chốt cách chọn lại seed khi thử lại và có cho phép tranh rỗng/đầy hay không.

## Rủi ro

Với bảng lớn hoặc mật độ không phù hợp, nhiều tranh không giải được nên có thể hết ngân sách. Không hứa tỷ lệ thành công; trả kết quả rõ để game đổi seed hoặc cấu hình.

## Nghiệm thu

- [ ] Chốt API/giới hạn và mọi lựa chọn còn mở qua AskUserQuestion.
- [ ] Test đỏ trước mã; kiểm tra tranh sinh ra thật sự `solved` bằng bộ giải tham chiếu độc lập, seed tất định, biên và hết lần thử.
- [ ] Đột biến có timeout, kill cả nhóm tiến trình; giải thích từng survivor.
- [ ] Export, snapshot API, CHANGELOG và dartdoc tiếng Anh.
- [ ] Analyze, test gốc và các cổng chất lượng; ghi kết quả thật khi đóng task.
