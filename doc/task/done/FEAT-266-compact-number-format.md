---
id: FEAT-266
title: "Định dạng số gọn locale-aware cho HUD (1.2K, 3.4M)"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `fmtNum` locale-aware và `fmtDur`; chưa có compact notation, nên app tự ghép K/M/B và dễ sai separator/locale.

## Rủi ro đã nêu

CLDR compact suffix khác theo locale; es/pt/id/th/ja hiện chưa được native-speaker review. Trước tiên kiểm capability của dependency `intl` hiện tại; không thêm dependency và không bịa suffix.

## Phạm vi đề xuất

- API ứng viên `fmtCompactNum(num, {locale, precision})`; giữ nguyên full formatting khi locale không có pattern đáng tin.
- Chốt rounding/rollover (999.95K -> 1M?), negative, NaN/infinity, precision 0..2, large values; không đổi `fmtNum`.
- Test các ngưỡng 999/1000/999.9K/1M, âm, precision, locale có pattern và fallback; expected độc lập.

## Câu hỏi mở

Suffix theo locale hay fallback? Đề xuất: dùng CLDR pattern từ dependency hiện có; nếu thiếu pattern thì fallback `fmtNum`, không dịch hậu tố bằng tay.

## Các bước

- [x] Chốt API, biên và câu hỏi mở; nếu còn nhiều hướng đáng kể, hỏi owner trước khi code.
- [x] Viết test trước; tính expected values độc lập; triển khai tối thiểu.
- [x] `ArgumentError` cho cấu hình sai từ caller; `SdkFailure.validation` cho dữ liệu runtime không tin cậy.
- [x] Mutation check: baseline xanh; timeout từng mutant và kill process group; không chạy mutant gây loop/OOM; stage source trước; giải thích survivor.
- [x] Export/API snapshot/check, CHANGELOG `## Unreleased`, dartdoc.
- [x] Analyze, root tests, 5 quality gates; ghi kết quả rồi move sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Scope, biên và failure contract được test.
- [x] Kết quả được đối chiếu độc lập, survivor được giải thích.
- [x] Public API có dartdoc về giới hạn và điều không hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/compact_number_format_test.dart`

## Kết quả thực hiện

- Phát hiện khi kiểm tra: kit ĐÃ có `fmtNumCompact` (K/M/B/T cố định, không theo locale) và `CurrencyCounter(compact: true)` đang dùng nó, nên không thêm hàm mới. Owner chọn qua AskUserQuestion: nâng cấp hàm cũ bằng `intl`, chấp nhận đổi cách hiển thị mặc định theo ngôn ngữ.
- API: `fmtNumCompact(num n, {String? locale, int precision = 1})`. Dùng `NumberFormat.compact` của `intl` 0.20.2, không thêm dependency hay khoá dịch. `locale` mặc định lấy `Get.locale` rồi `en`; `precision` 0..2 là số chữ số thập phân tối đa, không ép số 0 thừa. Locale `intl` không hỗ trợ dùng số đầy đủ kiểu en, không bịa hậu tố. `fmtNum` giữ nguyên.
- Dữ liệu đo trước khi viết mã (thử trực tiếp `intl`): en/th `1.5K`, vi `1,5 N`/`12,3 Tr`, es `1,5 mil`/`12,3 M`, pt `1,5 mil`/`12,3 mi`, id `1,5 rb`/`12,3 jt`, ja `1500`/`1234.6万`; de dùng `Mio.`. Test ghim các giá trị này, kể cả khoảng trắng không ngắt.
- Thay đổi hành vi có chủ đích, đã ghi CHANGELOG: hậu tố theo ngôn ngữ; làm tròn vượt ngưỡng đổi đơn vị (999.950 thành `1M`); số nhỏ giữ phần thập phân (12.56 thành `12.6`, trước đây bị cắt thành `13`). `CurrencyCounter(compact: true)` đổi theo, các test hiện có của nó vẫn đạt.
- Lỗi/biên tìm thấy khi đo: `intl` ném `UnsupportedError` nội bộ với NaN, vô cực và double rất lớn (`1e308`), và trả kết quả SAI âm thầm cho `1e100` (số nguyên bị cắt ở giới hạn 64 bit). Nay NaN, vô cực và double có độ lớn từ 2^63 trở lên là `ArgumentError`. Lần đầu tôi so sánh int với double nên `9223372036854775807` bị từ chối nhầm; test bắt được, đã sửa: chỉ chặn kiểu `double`.
- Test: 13 case mới, bảng 7 locale, locale từ `Get`, ghi đè rõ ràng, làm tròn qua ranh giới, locale lạ, locale vùng, các biên 2^63 và int lớn nhất, thông điệp lỗi do chính hàm tạo ra. Test cũ về `fmtNumCompact` và `CurrencyCounter` vẫn đạt.
- Kiểm tra mutant: 19 lượt đầu, 2 sống sót. `isNaN` thay `!isFinite` là mã dư (vô cực đã bị phép so sánh độ lớn chặn), đã đơn giản hoá và viết rõ lý do; `significantDigits = null` là tương đương trong mọi mẫu đo (kết quả y hệt khi bỏ) nhưng giữ lại để nêu ý định. Sau khi sửa, chạy lại 3 mutant (bỏ NaN, đổi NaN thành vô cực, bỏ chặn độ lớn), đều bị bắt. Tổng 22 lượt, mã được khôi phục và kiểm bằng git diff.
- Giới hạn đã biết: số từ 2^63 trở lên và NaN/vô cực không được định dạng (ném lỗi); es có `1000 M` cho tỷ vì mẫu của `intl` không có đơn vị tỷ rút gọn, và ja/de không rút gọn số nhỏ hơn 10.000/1.000.000 theo mẫu bản địa. Các bản dịch es/pt/id/th/ja của chính `intl`, không phải bản dịch máy của kit.
- Cổng cuối: analyze sạch (gốc và example); 5510 test gốc và 565 test example đạt; API check, dartdoc và năm quality gate đạt. Chưa chạy trên thiết bị thật.
