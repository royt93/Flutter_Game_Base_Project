---
id: FEAT-264
title: "Bộ sinh sliding puzzle có đường giải chắc chắn dùng Grid và SeededRandom"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<T>`, `SeededRandom`, `findPathBfs`/`findPathAStar` và `UndoStack`, nhưng chưa có bộ sinh puzzle trượt ô với đường giải được chứng nhận.

## Rủi ro đã nêu

Không sinh board ngẫu nhiên rồi chạy solver-until-solvable: không gian trạng thái tăng giai thừa. Sinh ngược từ goal qua các nước hợp lệ để mọi kết quả giải được theo construction; không thêm solver mới.

## Phạm vi đề xuất

- Thuần Dart. `SlidingPuzzleGenerator({required size, required seed, scrambleMoves})` sinh grid NxN gồm 0 (ô trống) và 1..N²-1; `size` giới hạn 2..5.
- Sinh từ board đích bằng các nước đi hợp lệ có seed; không undo ngay nước trước nếu còn lựa chọn; cùng seed/config cho cùng kết quả. Nếu trả cả scramble/reverse solution, không gọi đó là lời giải tối ưu.
- Config runtime sai trả `SdkFailure.validation`; không có retry loop không giới hạn.
- Test: permutation đúng, mọi board giải được bằng replay ngược chuỗi sinh, seed tất định, không no-op, size/steps biên; không gọi solver duyệt state-space.

## Câu hỏi mở

Độ khó theo số nước hay preset? Đề xuất: `scrambleMoves` rõ ràng; không khẳng định số nước = độ khó vì nước có thể triệt tiêu.

## Các bước

- [ ] Chốt API, biên và câu hỏi mở; nếu còn nhiều hướng đáng kể, hỏi owner trước khi code.
- [ ] Viết test trước; tính expected values độc lập; triển khai tối thiểu.
- [ ] `ArgumentError` cho cấu hình sai từ caller; `SdkFailure.validation` cho dữ liệu runtime không tin cậy.
- [ ] Mutation check: baseline xanh; timeout từng mutant và kill process group; không chạy mutant gây loop/OOM; stage source trước; giải thích survivor.
- [ ] Export/API snapshot/check, CHANGELOG `## Unreleased`, dartdoc.
- [ ] Analyze, root tests, 5 quality gates; ghi kết quả rồi move sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Scope, biên và failure contract được test.
- [ ] Kết quả được đối chiếu độc lập, survivor được giải thích.
- [ ] Public API có dartdoc về giới hạn và điều không hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/solvable_puzzle_generator_test.dart`
