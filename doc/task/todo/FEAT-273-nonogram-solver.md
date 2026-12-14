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

- `flutter test test/core/utils/nonogram_test.dart`
