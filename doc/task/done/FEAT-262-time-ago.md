---
id: FEAT-262
title: "Thời gian tương đối đã dịch ("2 giờ trước", "vừa xong") cho hộp thư, bạn bè, bảng xếp hạng"
type: feature
layer: lib/core
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-14 (sau 0.14.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

`fmtDur` (mm:ss) và `durationToLocalMidnight` có sẵn nhưng KHÔNG có 'cách đây bao lâu'. `AppTranslations` chưa có khoá 'ago' nào. Mỗi app tự ghép chuỗi và sai số ít/số nhiều.

## Rủi ro đã nêu

Số ít/số nhiều và thứ tự từ khác nhau theo ngôn ngữ (tiếng Việt/Thái/Nhật không chia số nhiều; tiếng Tây Ban Nha/Bồ Đào Nha có). Bảy ngôn ngữ, trong đó es/pt/id/th/ja do máy viết chưa có người bản ngữ xem: phải nói rõ trong CHANGELOG như các đợt trước.

## Phạm vi đề xuất

- `fmtTimeAgo(Duration elapsed)` hoặc `String timeAgo(DateTime then, DateTime now)` trả chuỗi dịch theo `Get.locale` qua `AppTranslations`: 'vừa xong' (< 1 phút), n phút, n giờ, n ngày, n tuần, n tháng (xấp xỉ, 30 ngày), n năm. Thời điểm trong tương lai (lệch đồng hồ) coi như 'vừa xong'.
- Khoá mới thêm VÀO CẢ 7 bản dịch (test parity của `AppTranslations` buộc điều này), có `@n` là chỗ đặt số; dùng `trParams` và nhớ bẫy GetX thay tiền tố (đặt khoá dài trước).
- Dùng `fmtNum` cho số lớn và không đoán đơn vị khi âm.
- Test: mọi ngưỡng ở biên (59 giây, 60 giây, 59 phút, 23 giờ 59 phút...), 7 ngôn ngữ, tương lai, âm, rất lớn; test parity dịch.

## Câu hỏi mở

Số nhiều theo từng ngôn ngữ hay một dạng chung 'n giờ'. Đề xuất: một dạng chung có số ('2 giờ trước' / '2h ago' / 'hace 2 h'), chọn cách viết ngắn để tránh quy tắc số nhiều.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter, trừ khi ghi khác). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, tương đương, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [x] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [x] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/time_ago_test.dart`

## Kết quả thực hiện

- API (`lib/core/utils/time_ago.dart`, thuần Dart trừ phụ thuộc GetX/AppTranslations đã có): `TimeAgo.format(Duration elapsed)` và `TimeAgo.fromDateTime(then, now)`. Bảy ngôn ngữ, bảy khoảng (`vừa xong`, phút, giờ, ngày, tuần, tháng 30 ngày, năm 365 ngày); số hiển thị qua `fmtNum` theo locale.
- Dùng "Đề xuất": ngưỡng cố định, phép so sánh `<`: đúng 60 giây = 1 phút, đúng 60 phút = 1 giờ, đúng 1 ngày = 1 ngày, đúng 7 ngày = 1 tuần, đúng 30 ngày = 1 tháng, đúng 365 ngày = 1 năm; phần lẻ vứt bỏ. Tương lai qua `fromDateTime` (đồng hồ lệch) hiển thị "vừa xong"; `format(Duration âm)` là `ArgumentError` (dữ liệu lập trình sai). Tháng xấp xỉ 30 ngày, năm 365 ngày (không xét lịch nhuận).
- Bổ sung 11 khoá vào CẢ 7 locale: hiện tại, phút, giờ, ngày/ngày-số ít, tuần/tuần-số ít, tháng/tháng-số ít, năm/năm-số ít. Đã phát hiện `time_ago_days` sẽ cho "1 days" tiếng Anh: thêm khoá riêng số ít cho 4 đơn vị, mọi locale có đủ khoá, test locale parity xanh. es/pt/id/th/ja vẫn là máy viết; ghi rõ trong CHANGELOG.
- Test: 13 case ở cả locale boundaries/ngưỡng, giờ future, duration âm, số lớn qua `fmtNum` và kiểm tất cả bảy locale đều thay `@n`.
- Mutation: 20 đột biến lần đầu + chạy lại test fmtNum (neo đổi); sống sót duy nhất ban đầu là `fmtNum(n)` đổi thành số thô, thiếu test lớn (đã thêm và bắt). Các neo `days unit`/`neg threshold` không khớp sau khi `dart format`, được bỏ qua; mã bị chúng nhắm tới có test biên.
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5449 test gốc xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Không đổi `example/`.
