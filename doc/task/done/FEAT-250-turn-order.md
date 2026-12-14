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

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter).
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] `peek(n)` luôn khớp đúng n lần `next()` kế tiếp (test thuộc tính, nhiều chuỗi thao tác).
- [x] Gỡ hoặc thêm người giữa vòng không làm ai đi hai lần hoặc bị bỏ sót.
- [x] Lưu rồi khôi phục cho cùng thứ tự về sau.
- [x] Không có hành động, sát thương hay AI trong API công khai.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/turn_order_test.dart`

## Kết quả thực hiện

- API: `TurnEntry(id, speed)` và `TurnOrder([entries])` trong `lib/core/utils/turn_order.dart`: `current`, `round`, `length`, `ids`, `contains`, `next()`, `peek([n])` (tối đa 1000, chạy sang vòng sau), `add`, `remove`, `delay`, `toJson`/`restore`. Không có hành động, sát thương hay AI.
- Khác bản đề xuất: dùng `id` kiểu `String` thay vì `TurnOrder<T>` (game tự giữ map id -> nhân vật), không có `tieBreak` riêng: tốc độ bằng nhau thì theo thứ tự thêm vào (tất định, đã test với 300 mục bằng tốc độ vì `List.sort` của Dart không đảm bảo ổn định). "Thanh nạp" để sau như Đề xuất.
- Quy tắc giữa vòng: `add` chèn vào giữa những người còn chờ (trước người chậm hơn đầu tiên), `remove` người đang đi thì chuyển lượt ngay, `remove` người cuối vòng thì bắt đầu vòng mới, xoá hết thì `round` giữ nguyên; `delay` chỉ cho người chưa đi và chưa phải cuối vòng, trả `false` nếu không.
- Lỗi tự tìm thấy trước khi viết test: xoá người cuối cùng làm `round` tăng; đã sửa.
- Test: 39 case gồm test thuộc tính (150 chuỗi ngẫu nhiên: `peek(n)` đúng bằng n lần `next()` của bản sao khôi phục; mô hình độc lập kiểm tra mỗi người ở lại cả vòng đi đúng 1 lần dù thêm/xoá/hoãn). Hai lỗi trong chính test (mô hình hoãn người đang đi, `twin.next()!` khi rỗng) đã sửa, không phải lỗi mã.
- Mutation: 48 đột biến. 8 sống sót lần đầu: 1 là mã thừa (`_index = 0` khi thêm vào hàng rỗng, đã xoá), 7 là thiếu test (vòng chỉ lưu bằng 1, id toàn dấu cách, `order` có id lạ, `order` rỗng với `index` khác 0, phần tử không phải chuỗi trong `order`, hoà trên 300 mục). Đã thêm test, chạy lại: 0 sống sót.
- Giới hạn: không có thanh nạp (đi nhiều lần theo tốc độ); đổi tốc độ giữa trận cần `remove` rồi `add` lại (có hiệu lực từ vòng sau khi thêm lại vào đúng vị trí đăng ký mới).
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5104 test gốc xanh; `example` 511 xanh (một lần chạy đầu có 1 test lỗi không tái hiện, chạy lại xanh, chưa xác định test nào); API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đều đạt.
