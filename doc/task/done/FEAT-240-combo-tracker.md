---
id: FEAT-240
title: "ComboTracker: đếm combo theo cửa sổ thời gian, bội số, hết hạn, serializable (phần tính, không có UI)"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-08 (sau đợt 0.12.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Grep trong `lib`: có `ComboMeterBar` (thanh hiển thị, có bậc màu 1x..5x), `FloatingComboText`, `ComboHeatBackground`, nhưng KHÔNG có lớp nào đếm combo (`ComboTracker`, bộ đếm combo). Mỗi game phải tự viết phần tính rồi nối vào các widget trên.

## Rủi ro đã nêu

Luật combo khác nhau theo game (một số reset khi trượt, một số chỉ hết hạn theo thời gian, một số tăng bội số theo bậc). Chỉ làm phần chung tối thiểu; không đưa luật tính điểm vào.

## Phạm vi đề xuất

- `ComboTracker({windowMs, maxMultiplier = 5, stepEvery = 1})` thuần Dart: `hit(nowMs)` tăng chuỗi nếu còn trong `windowMs` kể từ lần `hit` trước, ngược lại bắt đầu chuỗi mới (chuỗi = 1); `miss()` đặt về 0; `expireIfIdle(nowMs)`; `count`, `multiplier` (kẹp `1..maxMultiplier`, tăng mỗi `stepEvery` lần), `best`; `toJson/restore` (`restore` trả `SdkResult<void>`, không ném).
- Thời gian do game đưa vào (số nguyên mili giây, ví dụ từ `GameTimeController`), không đọc đồng hồ thật, để deterministic và test được.
- Test biên: hit đúng ranh giới `windowMs` (bằng thì còn, hơn 1ms thì hết), thời gian đi lùi (từ chối hoặc coi như cùng thời điểm, ghi rõ), `maxMultiplier` kẹp, `best` không giảm khi reset, lưu/khôi phục giữa chừng.

## Câu hỏi mở

Thời gian đi lùi: bỏ qua lần `hit` đó hay ném `ArgumentError`. Đề xuất: ném `ArgumentError` với `nowMs` nhỏ hơn lần trước (lỗi lập trình), còn `restore` từ JSON hỏng trả `SdkFailure`.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter).
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check, chạy từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn), baseline phải xanh trước; đột biến sống sót phải được giải thích (thiếu test hay mã thừa).
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai (`tool/dartdoc_coverage_check.dart`).
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] `windowMs <= 0`, `maxMultiplier < 1`, `stepEvery < 1` là `ArgumentError`.
- [x] Ranh giới cửa sổ có test hai phía (bằng và hơn 1ms).
- [x] Cùng chuỗi `hit/miss` cho cùng kết quả mỗi lần chạy; lưu rồi khôi phục tiếp tục đúng.
- [x] Không phụ thuộc Flutter; không sửa `ComboMeterBar`.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/combo_tracker_test.dart`

## Kết quả thực hiện

- API: `ComboTracker({windowMs, maxMultiplier = 5, stepEvery = 1})`, `hit(nowMs) -> count`, `miss()`, `expireIfIdle(nowMs) -> bool`, `count`, `best`, `multiplier`, `lastHitMs`, `toJson()`, `restore(json) -> SdkResult<void>`. Dùng câu trả lời mặc định của "Câu hỏi mở" (đề xuất): thời gian âm hoặc đi lùi so với lần `hit` trước là `ArgumentError`; `restore` từ JSON hỏng trả `SdkFailure` và không đổi gì.
- Quy ước: `hit` đúng `windowMs` sau lần trước vẫn nối chuỗi; trễ hơn 1ms thì chuỗi mới (đếm lại từ 1). `multiplier = 1 + (count-1) ~/ stepEvery`, kẹp `maxMultiplier`.
- Test: 23 case. Mutation: 35 đột biến, 1 sống sót và là đột biến tương đương (đổi `>` thành `>=` ở phép kẹp bội số, cả hai nhánh cùng trả `maxMultiplier` khi bằng nhau). Một neo đột biến ban đầu bị trượt do `dart format` xuống dòng nên đã chạy lại đột biến đó riêng: bị bắt.
- Giới hạn: không có luật tính điểm, không sửa `ComboMeterBar`.

