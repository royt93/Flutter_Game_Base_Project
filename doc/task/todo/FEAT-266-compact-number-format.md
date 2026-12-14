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

- `flutter test test/core/utils/compact_number_format_test.dart`
