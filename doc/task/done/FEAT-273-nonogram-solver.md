---
id: FEAT-273
title: "Nonogram: sinh số gợi ý từ ảnh nhị phân, bộ giải dòng kiểm tra giải được không cần đoán"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<bool>`, `SeededRandom`, `SdkResult`. Chưa có tiện ích nonogram hay bộ giải ràng buộc theo dòng.

## Rủi ro đã nêu

Giải nonogram tổng quát là NP-khó; chỉ làm bộ giải theo từng dòng lặp tới điểm dừng, báo rõ khi cần đoán thay vì thử vét cạn. Giới hạn cỡ bảng 5..30.

## Phạm vi đề xuất

- `NonogramClues.fromGrid(Grid<bool>)` sinh gợi ý hàng và cột.
- `NonogramSolver.solve(clues)` giải bằng suy luận từng dòng; trả `solved`, `stuck` (còn ô chưa xác định) hoặc `contradiction`.
- `NonogramChecker.check(clues, grid)` báo hàng/cột còn sai của lời giải người chơi.
- Test: đối chiếu với vét cạn trên bảng nhỏ, đề giải được không cần đoán, đề cần đoán thì báo `stuck`, gợi ý sai thì `contradiction`, biên 5 và 30.

## Câu hỏi mở

Có cần sinh đề ngẫu nhiên có seed đảm bảo giải được không? Đề xuất: bản đầu chỉ làm gợi ý, bộ giải và kiểm tra; sinh đề để task sau.

## Các bước

- [x] Chốt API, biên và câu hỏi mở; nếu còn nhiều hướng đáng kể, hỏi owner trước khi code.
- [x] Viết test trước và xác nhận đỏ; tính giá trị kỳ vọng độc lập; triển khai tối thiểu.
- [x] `ArgumentError` cho cấu hình sai từ caller; `SdkFailure.validation` cho dữ liệu runtime không tin cậy; `restore` không bao giờ ném.
- [x] Mutation check: baseline xanh; timeout từng mutant và kill cả nhóm tiến trình; không chạy mutant gây vòng lặp vô hạn; stage nguồn trước; giải thích mọi survivor.
- [x] Export, snapshot/check API, CHANGELOG (tiếng Anh) trong `## Unreleased`, dartdoc (tiếng Anh).
- [x] Analyze, test gốc, 5 quality gate; ghi kết quả thật rồi chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Biên và hợp đồng lỗi trong Phạm vi đều có test; giá trị kỳ vọng đối chiếu độc lập.
- [x] Dữ liệu không tin cậy không làm hỏng trạng thái hay treo; `restore` không bao giờ ném.
- [x] Mọi API công khai có dartdoc (tiếng Anh) nêu giới hạn và điều không hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/nonogram_test.dart`

## Kết quả thực hiện

- Câu hỏi mở chốt theo đề xuất: bản đầu chỉ gồm gợi ý, bộ giải và kiểm tra; chưa sinh đề ngẫu nhiên.
- API: `NonogramClues.create/fromGrid` (mỗi cạnh 5..30, run >= 1, mỗi dòng cùng khoảng trống phải vừa độ dài; không kiểm hàng và cột khớp nhau, việc đó là của `contradiction`), `NonogramSolver.solve(clues)` trả `NonogramSolveResult` (`status` solved/stuck/contradiction và lưới `NonogramCell`), `NonogramChecker.check(clues, picture)` trả hàng và cột sai. Checker so sánh run, không so đáp án lưu sẵn, nên mọi tranh thoả gợi ý đều được chấp nhận.
- Bộ giải suy luận từng dòng bằng quy hoạch động hai chiều (cách đặt các run từ trái và từ phải), lặp đến khi không đổi, không đoán và không tìm kiếm. Bảng 30x30 xong trong vài mili giây. `stuck` không phân biệt được đề cần đoán với đề nhiều lời giải (ghi trong dartdoc và CHANGELOG). Khi mâu thuẫn trả lưới toàn `unknown` thay vì một lưới nửa vời.
- Đối chiếu: ba lớp. (1) vét cạn mọi cách xếp hàng, trên 320 bảng nhỏ (từ tranh, và gợi ý bị làm hỏng): mọi ô bộ giải khẳng định đều đúng với mọi lời giải thật, `solved` luôn có đúng một lời giải, `contradiction` luôn không có lời giải. (2) một bộ giải tham chiếu viết chậm theo cách liệt kê mọi cách xếp của dòng, so khớp tranh từng ký tự trên 600 bảng, gồm cả bảng rộng và cao. (3) các đề biết trước (dấu cộng, bảng rỗng, đầy, đề nhiều nghiệm, đề mâu thuẫn).
- Test: 20 case. Mutant: 53 mutant lượt đầu (4 neo trượt), 24 sống sót. Nguyên nhân chính là các đường kiểm tra bị trùng lặp (kiểm cỡ bảng bị lặp ở `fromGrid` và `create`, nhánh `changed` của vòng hàng thừa, ba đoạn của bước kết luận không bao giờ chạy), nên đã XOÁ mã dư thay vì thêm test; còn lại thiếu test (số hàng và cột tối đa, ô trống trước đoạn cuối, độ dài run ngắn hơn) nên bổ sung. Chạy lại toàn bộ: 3 survivor cuối là mã chết, đã xoá, mutant lân cận 11/11 bị bắt.
- Giới hạn: không sinh đề, không tìm kiếm có đoán, không đảm bảo gợi ý ngẫu nhiên có lời giải duy nhất.
- Cổng cuối: analyze sạch; 5685 test gốc và 577 test example, API check, dartdoc, 5 quality gate đạt. Chưa có màn demo, chưa chạy trên thiết bị thật.

