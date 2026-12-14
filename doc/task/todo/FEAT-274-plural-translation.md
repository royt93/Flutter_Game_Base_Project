---
id: FEAT-274
title: "Chọn khoá dịch số ít/số nhiều theo ngôn ngữ cho bản dịch"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

`timeAgo` tự có quy ước hậu tố `_one`; `AppTranslations` có 7 locale. Chưa có hàm chung chọn khoá theo số lượng.

## Rủi ro đã nêu

Quy tắc số nhiều của nhiều ngôn ngữ (Nga, Ả Rập, Ba Lan) phức tạp hơn một/nhiều; 7 locale hiện có chỉ cần một/khác, và vi, ja, th, id không phân biệt. Không tự chế quy tắc cho ngôn ngữ chưa hỗ trợ.

## Phạm vi đề xuất

- `trPlural(String key, num count, {Map<String, String> params})` chọn `key_one` khi locale có số ít và count đúng 1, ngược lại `key`; vi, ja, th, id luôn dùng `key`.
- Thiếu khoá `_one` thì rơi về `key`; tự thêm tham số `@count` đã định dạng bằng `fmtNum`.
- Chuyển `timeAgo` sang dùng hàm này nếu không đổi kết quả.
- Test: mọi locale hiện có, 0, 1, 2, số âm và số thập phân, khoá thiếu, `@count` có dấu phân cách.

## Câu hỏi mở

`count` thập phân tính là số nhiều? Đề xuất: chỉ đúng 1 là số ít.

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

- `flutter test test/core/utils/plural_translation_test.dart`
