---
id: FEAT-271
title: "Engine xếp khối kiểu block puzzle: đặt khối trên bảng, xoá hàng/cột đầy, combo, hết nước đi"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<T>`, `ShuffleBag`, `ComboTracker`, `SeededRandom`, `UndoStack`. Chưa có luật trò xếp khối đặt tay (bảng 8x8, ba khối cho trước, xoá hàng/cột đầy).

## Rủi ro đã nêu

Bộ khối và công thức điểm là quyết định thiết kế của từng game; engine không được tự áp một bộ duy nhất. Không xoay khối, không hoạt ảnh, không giao diện, không đồng hồ.

## Phạm vi đề xuất

- `BlockPuzzleEngine.create({width, height, pieces, seed})` với `pieces` do caller đưa (mỗi khối là danh sách ô tương đối), bảng 4..16 mỗi cạnh.
- Mỗi lượt phát ba khối từ túi có seed; `place(pieceIndex, origin)` trả `SdkResult` với danh sách ô đã xoá, số hàng/cột xoá cùng lúc.
- Hết nước đi khi không khối nào còn chỗ đặt; thua phải chính xác, không dựa vào ước lượng.
- Điểm và combo trả dạng số liệu thô (ô đặt, dòng xoá, chuỗi liên tiếp) để game tự quy ra điểm.
- `toJson`/`restore` không ném, kiểm tra ô trống/đầy hợp lệ, khối chờ hợp lệ.
- Test: đối chiếu mô hình viết riêng trên nhiều ván có seed, xoá đồng thời hàng và cột, bảng đầy, bất khả thi, khôi phục từ lưu hỏng.

## Câu hỏi mở

Điểm số tính trong engine hay để game quyết? Đề xuất: engine chỉ báo số liệu thô.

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

- `flutter test test/core/utils/block_puzzle_engine_test.dart`
