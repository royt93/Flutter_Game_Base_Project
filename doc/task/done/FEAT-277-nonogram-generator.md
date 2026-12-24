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

- [x] Chốt API/giới hạn và mọi lựa chọn còn mở qua AskUserQuestion.
- [x] Test đỏ trước mã; kiểm tra tranh sinh ra thật sự `solved` bằng bộ giải tham chiếu độc lập, seed tất định, biên và hết lần thử.
- [x] Đột biến có timeout, kill cả nhóm tiến trình; giải thích từng survivor.
- [x] Export, snapshot API, CHANGELOG và dartdoc tiếng Anh.
- [x] Analyze, test gốc và các cổng chất lượng; ghi kết quả thật khi đóng task.

## Kết quả thực hiện

- Hai câu hỏi mở chốt qua AskUserQuestion: mọi lần thử dùng một dòng số ngẫu nhiên theo seed (lần sau nối tiếp lần trước), và loại tranh rỗng/đầy (tính là một lần thử hỏng).
- API: `NonogramGenerator.generate({width, height, seed, density = 0.5, maxAttempts = 100})` trả `SdkResult<NonogramPuzzle>` (`picture`, `clues`, `attempts`). Cạnh 5..30, `density` 0.2..0.8 (NaN bị từ chối), `maxAttempts` 1..1000. Hết số lần thử là lỗi KHÔNG thuộc validation và `retryable: true`, kèm gợi ý đổi seed, nhỏ bảng, mật độ gần 0.5 hoặc tăng lần thử.
- Tranh được nhận chỉ khi `NonogramSolver` trả `solved`, nên chơi được bằng suy luận từng dòng, không cần đoán.
- Đo trước khi viết tài liệu (bộ giải tham chiếu Python, 40 tranh mỗi dòng): 8x8 mật độ 0.3 chỉ 8/40 giải được, 0.7 được 39/40; 10x10 mật độ 0.3 là 0/40, 0.7 là 40/40; 12x12 mật độ 0.3 là 0/40, 0.7 là 36/40. Vì vậy dartdoc và CHANGELOG nêu rõ mật độ dưới 0.4 từ 10x10 trở lên gần như luôn hết lần thử, còn 0.5 đến 0.7 thường thành công trong vài lần.
- Giá trị chuẩn: 5 tranh (cỡ và seed khác nhau gồm seed âm và lớn) cùng số lần thử, cộng các ca biên (lần đầu rỗng, lần đầu đầy, lần đầu không giải được), tính độc lập bằng Python cài lại `SeededRandom` và bộ giải theo cách liệt kê mọi cách xếp. Test còn kiểm 40 tranh sinh ra bằng `NonogramSolver` và `NonogramChecker`.
- Test: 11 case. Mutant: 26, 2 sống sót đều tương đương (đổi `<` thành `<=` trên số thực, xác suất bằng đúng gần 0; và một mutant chỉ thêm chú thích). Không có mã dư.
- Giới hạn: không đảm bảo thành công, không đảm bảo tranh nhận ra được hình, không sinh đề nhiều lời giải; chưa nối vào màn demo (còn dùng ba tranh cố định).
- Cổng cuối: analyze sạch, 5701 test gốc, API check, dartdoc, 5 quality gate đạt.

