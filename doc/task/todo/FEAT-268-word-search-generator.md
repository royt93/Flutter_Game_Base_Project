---
id: FEAT-268
title: "Sinh lưới tìm chữ có seed: đặt từ theo tám hướng, điền ô còn lại"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<T>`, `SeededRandom`, `generateMaze`. Chưa có bộ sinh lưới tìm chữ; game tìm chữ phải tự viết phần đặt từ không xung đột và điền ngẫu nhiên.

## Rủi ro đã nêu

Bảng chữ cái và cách chuẩn hoá phụ thuộc ngôn ngữ (dấu tiếng Việt, tiếng Thái và Nhật không có khoảng trắng giữa từ). Chỉ nhận ký tự do caller cung cấp, không tự chuẩn hoá chữ; từ không đặt vừa phải được báo rõ, không thử lại vô hạn.

## Phạm vi đề xuất

- `WordSearchGenerator.generate({size, words, seed, directions, alphabet})` trả `SdkResult<WordSearchPuzzle>` gồm `Grid<String>` và vị trí/hướng từng từ đặt được.
- Mỗi từ có thể chồng lên từ khác ở ô trùng chữ; thử có giới hạn số lần cho mỗi từ; danh sách từ không đặt được trả trong kết quả hoặc là lỗi (chốt khi làm).
- Hướng chọn được 4 hoặc 8; ô còn lại điền từ `alphabet` do caller cung cấp.
- Giới hạn size 4..30, số từ, độ dài từ; từ rỗng, trùng, dài hơn lưới hoặc có ký tự ngoài `alphabet` khi `alphabet` bắt buộc là validation.
- Test: mọi từ đặt được thật sự đọc ra đúng theo vị trí/hướng đã báo, seed tất định, không đặt đè xung đột chữ, lưới đầy từ, từ bất khả thi.

## Câu hỏi mở

Từ đặt không được thì lỗi cả lưới hay trả danh sách bỏ sót? Đề xuất: trả danh sách bỏ sót để game quyết định.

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

- `flutter test test/core/utils/word_search_generator_test.dart`
