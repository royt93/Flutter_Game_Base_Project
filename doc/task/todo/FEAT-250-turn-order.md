---
id: FEAT-250
title: "TurnOrder<T>: hàng chờ lượt theo tốc độ/ưu tiên cho game theo lượt, thêm bớt người giữa trận, lưu được"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất của Claude 2026-12-13 (sau 0.12.0 và đợt FEAT-240..247), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Quét `lib`: không có hàng chờ lượt (turn order/initiative). Có `StateMachine` (trạng thái cục bộ của một thực thể) và `WaveSchedule` (lịch theo thời gian thực), đều không giải bài toán 'ai đi tiếp'.

## Rủi ro đã nêu

Dễ phình thành engine chiến đấu (hiệu ứng, trạng thái, hành động). Chỉ làm THỨ TỰ lượt, không có hành động, sát thương hay AI.

## Phạm vi đề xuất

- `TurnOrder<T>({required List<TurnEntry<T>> entries})` với mỗi mục có `id`, `speed` (số nguyên) và tuỳ chọn `tieBreak`: `current`, `next()` (sang lượt kế, tự bắt đầu vòng mới khi hết), `peek(n)` (xem trước n lượt), `round`, `add`, `remove` (giữa vòng: người bị gỡ mất lượt còn lại, người thêm vào xếp theo tốc độ cho phần còn lại), `delay(id)`; thứ tự xác định, hoà tốc độ phá bằng thứ tự đăng ký (hoặc `tieBreak`), không dùng ngẫu nhiên.
- `toJson/restore` an toàn (`SdkResult`).
- Test: thứ tự theo tốc độ, hoà, thêm/bớt giữa vòng, gỡ chính người đang đi, vòng mới, `peek` khớp `next`, lưu giữa vòng rồi tiếp tục.

## Câu hỏi mở

Tốc độ cao đi trước hay có kiểu 'thanh nạp' (đi nhiều lần hơn). Đề xuất: chỉ thứ tự theo tốc độ mỗi vòng, thanh nạp để task sau nếu có nhu cầu.

## Các bước (mỗi bước một commit, tick khi xong)

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter).
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] `peek(n)` luôn khớp đúng n lần `next()` kế tiếp (test thuộc tính, nhiều chuỗi thao tác).
- [ ] Gỡ hoặc thêm người giữa vòng không làm ai đi hai lần hoặc bị bỏ sót.
- [ ] Lưu rồi khôi phục cho cùng thứ tự về sau.
- [ ] Không có hành động, sát thương hay AI trong API công khai.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/turn_order_test.dart`
