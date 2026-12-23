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

- `flutter test test/core/utils/sudoku_generator_test.dart`

## Kết quả thực hiện

- Câu hỏi mở chốt theo đề xuất: không phân loại độ khó, chỉ chọn theo số ô cho sẵn.
- API: `SudokuGenerator.generate({seed, givens = 30, maxNodesPerCheck = 100000})`, `Sudoku.solve(board, {maxSolutions = 2, maxNodes = 100000})`, `Sudoku.conflicts(board)`, `Sudoku.nextHint(board)`; kiểu `SudokuPuzzle`, `SudokuSolveResult`, `SudokuHint`, `SudokuHintKind`. Bàn là `Grid<int>` 9x9, 0 là ô trống. Sai kích thước hoặc giá trị là `SdkFailure.validation`.
- Sinh đề: điền bàn đầy ngẫu nhiên có seed, rồi gỡ từng ô theo thứ tự xáo, chỉ giữ việc gỡ nếu bộ giải vẫn chứng minh đúng một nghiệm. Mỗi lần kiểm tra có ngân sách nút (`maxNodesPerCheck`); kiểm tra hết ngân sách được coi là KHÔNG gỡ được, nên không bao giờ ra đề nhiều nghiệm. `givens` chỉ là mục tiêu: đề giữ nhiều ô hơn nếu không gỡ thêm được (22 thường không đạt; seed 0 và 123456789 dừng ở 24 và 25), ghi trong dartdoc và CHANGELOG.
- Bộ giải: tìm kiếm theo ô ít ứng viên nhất, dừng ở `maxSolutions`, đếm nút để không treo; `complete` false khi hết ngân sách.
- Gợi ý: ô đơn trần (một ứng viên) trước, rồi ô đơn ẩn theo hàng, cột, khối; không đoán; trả null khi chưa tìm được (kể cả bàn còn giải được). Bàn có xung đột là validation.
- Giá trị chuẩn: 6 đề cùng đáp án (seed dương, âm, lớn, 0; mục tiêu 22, 25, 30, 40, 60) tính độc lập bằng Python cài lại thuật toán và `SeededRandom`, cố định trong test. Tính duy nhất nghiệm của mọi đề sinh ra được kiểm bằng một bộ đếm nghiệm viết riêng, khác hẳn bộ giải trong mã.
- Test: 24 case. Mutant: lượt đầu 61 mutant (2 neo trượt do format), 7 sống sót: 1 mã dư (xoá `bestCount == 0`, vì vòng lặp rỗng đã trả false), 6 thiếu test (bàn có số lặp nhưng vẫn điền được, ngân sách đúng bằng số nút cần, cặp ô liền kề trong `conflicts`, ngân sách hết sau khi đã thấy một nghiệm). Bổ sung test, chạy lại: 7/7 bị bắt; một mutant tôi tự dựng không đổi hành vi nên không tính.
- Giới hạn: chỉ 9x9, không xếp độ khó, gợi ý chỉ hai kỹ thuật, không đảm bảo `givens` đạt đúng mục tiêu thấp.
- Cổng cuối: analyze sạch; 5665 test gốc, API check, dartdoc, 5 quality gate đạt. Chưa có màn demo, chưa chạy trên thiết bị thật.

