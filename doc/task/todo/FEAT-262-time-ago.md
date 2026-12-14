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

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter, trừ khi ghi khác). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, tương đương, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [ ] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [ ] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/time_ago_test.dart`
