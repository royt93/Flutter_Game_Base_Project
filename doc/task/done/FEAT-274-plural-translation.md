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

- `flutter test test/core/utils/plural_translation_test.dart`

## Kết quả thực hiện

- Câu hỏi mở chốt qua AskUserQuestion: quy ước đơn giản. Chỉ đúng 1 chọn `_one`, và chỉ ở en/es/pt khi khoá `_one` có trong locale hiện tại (cả bản vùng như `en_GB` lẫn bản ngôn ngữ); số khác, số thập phân, vi/ja/th/id và locale lạ dùng khoá gốc với cơ chế dự phòng của GetX. Không phải toàn bộ quy tắc CLDR (ghi trong dartdoc và CHANGELOG).
- API: `trPlural(key, count, {params})`. `@count` dành riêng, định dạng theo locale (`fmtNum` cho số nguyên, `NumberFormat` cho số thập phân). Các tham số khác thay trong một lượt qua regex `@\w+`, nên không va chạm tiền tố (`@count` và `@countMax`) và không bung đệ quy giá trị. Không sửa `params`. NaN, vô cực và double từ 2^63 trở lên ném `ArgumentError`.
- Không chuyển `TimeAgo` sang hàm này: khoá của nó là `time_ago_day_one`, `time_ago_week_one`... (đặt giữa tên, không theo mẫu `<khoá>_one`) và đổi tên khoá sẽ phá bản dịch hiện có; kết quả của `TimeAgo` giữ nguyên. Đây là chỗ lệch so với phạm vi đề xuất, đã ghi vào CHANGELOG.
- Test: 7 case (en/es/pt, vi/ja/th/id, locale vùng, thiếu khoá `_one` không mượn số ít tiếng Anh, locale lạ và không có locale, định dạng số và tham số, giá trị không hợp lệ).
- Kiểm tra mutant: 15 mutant, lượt đầu 2 sống sót (khoá `_one` chỉ có ở locale vùng; biên đúng 2^63). Bổ sung hai ca, chạy lại: 15/15 bị bắt, không có mã dư.
- Cổng cuối: analyze sạch; API check, dartdoc, bốn quality gate (accessibility, SBOM, giấy phép tài nguyên, hàm cũ) đạt. Test gốc 5611 đạt, 2 lỗi KHÔNG do thay đổi này: cổng ngân sách hiệu năng báo số đo thiết bị thật quá hạn (2026-11-21, hạn 30 ngày), nên cổng đó cũng đỏ. Cần đo lại trên thiết bị thật (xem ghi chú bàn giao).

