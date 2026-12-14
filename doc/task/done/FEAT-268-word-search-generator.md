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

- `flutter test test/core/utils/word_search_generator_test.dart`

## Kết quả thực hiện

- Câu hỏi mở chốt theo đề xuất: từ không đặt được nằm trong `skipped` của kết quả, không làm hỏng cả lưới; game tự quyết (đổi seed, tăng cỡ lưới).
- API: `WordSearchGenerator.generate({size, words, alphabet, seed, directions = 8, maxAttempts = 100})` trả `SdkResult<WordSearchPuzzle>` (`grid`, `placed`, `skipped`). `PlacedWord` có `word`, `start`, `direction` và `cells` (để tô sáng khi tìm thấy). `WordSearchDirection` có 8 hướng, 4 hướng đầu là thẳng. `alphabet` bắt buộc, dùng đúng như caller đưa; mỗi ô là một code point nên chữ có dấu phải ở dạng dựng sẵn (ghi trong dartdoc).
- Thuật toán: đặt từ dài trước (hoà thì theo thứ tự đưa vào), mỗi từ thử tối đa `maxAttempts` lần với hướng và vị trí ngẫu nhiên đã giới hạn để từ luôn nằm trong lưới (nên mỗi lượt chỉ bị loại vì xung đột chữ), ô còn lại điền từ `alphabet`. Chồng chữ chỉ khi trùng ký tự.
- Giá trị chuẩn: 3 lưới (8 hướng, 4 hướng với seed âm, và ca có từ bị bỏ sót) tính độc lập bằng Python cài lại thuật toán và `SeededRandom`, cố định trong test.
- Test: 14 case: biên mọi tham số (size 4/30, hướng 4/8, số lần thử 1/10000, bảng chữ 200, 100 từ), ba lưới chuẩn, 60 seed x 2 chế độ hướng kiểm tra từ đọc lại đúng, nằm trong lưới, không mất từ nào, giữ thứ tự đưa vào, ô điền chỉ dùng chữ trong bảng, chồng chữ có xảy ra, seed tất định, chữ có dấu, tiếng Nhật, emoji.
- Kiểm tra mutant: 40 mutant, 2 sống sót ở lượt đầu: kiểm tra bảng chữ rỗng/quá dài thực ra vẫn bị bắt bởi lỗi "chữ không thuộc bảng" nên test chỉ so chuỗi "alphabet" chung chung. Siết test để so đúng thông điệp, chạy lại: 0 sống sót. Không có mã dư.
- Giới hạn đã biết: không chặn việc ô điền ngẫu nhiên vô tình tạo ra một lần xuất hiện thứ hai của một từ (ghi trong dartdoc và CHANGELOG); không chuẩn hoá chữ; không đảm bảo mọi từ đặt vừa.
- Cổng cuối: analyze sạch; 5569 test gốc đạt; API check, dartdoc, 5 quality gate đạt. Chưa có màn demo trong example, chưa chạy trên thiết bị thật.

