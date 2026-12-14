---
id: FEAT-272
title: "Sudoku: sinh đề có lời giải duy nhất theo seed, kiểm tra xung đột và gợi ý ô tiếp theo"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<T>`, `SeededRandom`, `SdkResult`. Chưa có bộ sinh hay bộ giải ô số logic nào.

## Rủi ro đã nêu

Kiểm tra nghiệm duy nhất tốn CPU và có thể chạy rất lâu nếu để mở; mọi vòng lặp giải phải có giới hạn số bước rõ ràng và báo `SdkFailure` khi vượt. Chỉ cỡ 9x9 chuẩn ở bản đầu.

## Phạm vi đề xuất

- `SudokuGenerator.generate({seed, givens})` trả `SdkResult<SudokuPuzzle>` gồm đề, đáp án và số ô cho sẵn; `givens` trong 22..60.
- Bộ giải đếm nghiệm có dừng sớm ở 2 để chứng minh duy nhất; giới hạn số bước, vượt thì lỗi chứ không treo.
- `SudokuBoard.conflicts` liệt kê ô xung đột; `nextHint` chọn ô có một ứng viên (single) trước, không bịa nước đi.
- Mọi đề sinh ra phải đúng một nghiệm, kiểm bằng bộ giải độc lập viết trong test.
- Test: đáp án hợp lệ, đề duy nhất nghiệm, seed tất định, giới hạn bước, đầu vào sai.

## Câu hỏi mở

Có cần mức độ khó (theo kỹ thuật giải cần dùng) không? Đề xuất: bản đầu chỉ chọn theo số ô cho sẵn, không phân loại độ khó.

## Các bước

- [ ] Chốt API, biên và câu hỏi mở; nếu còn nhiều hướng đáng kể, hỏi owner trước khi code.
- [ ] Viết test trước và xác nhận đỏ; tính giá trị kỳ vọng độc lập; triển khai tối thiểu.
- [ ] `ArgumentError` cho cấu hình sai từ caller; `SdkFailure.validation` cho dữ liệu runtime không tin cậy; `restore` không bao giờ ném.
- [ ] Mutation check: baseline xanh; timeout từng mutant và kill cả nhóm tiến trình; không chạy mutant gây vòng lặp vô hạn; stage nguồn trước; giải thích mọi survivor.
- [ ] Export, snapshot/check API, CHANGELOG (tiếng Anh) trong `## Unreleased`, dartdoc (tiếng Anh).
- [ ] Analyze, test gốc, 5 quality gate; ghi kết quả thật rồi chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Biên và hợp đồng lỗi trong Phạm vi đều có test; giá trị kỳ vọng đối chiếu độc lập.
- [ ] Dữ liệu không tin cậy không làm hỏng trạng thái hay treo; `restore` không bao giờ ném.
- [ ] Mọi API công khai có dartdoc (tiếng Anh) nêu giới hạn và điều không hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/sudoku_generator_test.dart`
