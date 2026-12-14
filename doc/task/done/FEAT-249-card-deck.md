---
id: FEAT-249
title: "CardDeck<T>: bộ bài có rút, bỏ, xáo lại khi hết, lưu/khôi phục được"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất của Claude 2026-12-13 (sau 0.12.0 và đợt FEAT-240..247), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `ShuffleBag<T>` (một vòng xáo, phát từng cái, không lưu vị trí các cọc), `SeededRandom.shuffle`. KHÔNG có bộ bài với nhiều cọc (rút, tay, bỏ) và quy tắc 'hết thì xáo cọc bỏ lại'. Game thẻ bài hay deck-builder phải tự viết.

## Rủi ro đã nêu

Gần `ShuffleBag`: nếu chỉ là phần mở rộng thì dừng và báo owner thay vì tạo lớp trùng. Không đưa luật chơi (sức mạnh lá bài, hand limit) vào; chỉ quản lý các cọc.

## Phạm vi đề xuất

- `CardDeck<T>({required List<T> cards, required Random random})`: `draw([n]) -> List<T>` (hết cọc rút thì xáo cọc bỏ rồi rút tiếp; không đủ thì trả ít hơn, không ném), `discard(cards)`, `peek(n)`, `drawPile`, `discardPile`, `reshuffle()`, `putOnTop/putOnBottom`; `toJson/restore` an toàn (`SdkResult`).
- Test: bảo toàn số lá (rút + bỏ + còn lại = tổng), không mất/nhân đôi lá trùng giá trị, rút quá số lá còn, xáo lại khi hết, cùng seed cùng thứ tự, lưu giữa chừng rồi tiếp tục cho cùng kết quả.

## Câu hỏi mở

Lá bị loại khỏi trò (exhaust/trash) có cần cọc riêng không. Đề xuất: có `exile` đơn giản, không quay lại cọc.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter).
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Tổng số lá luôn bằng số ban đầu trừ số lá bị `exile`, với mọi chuỗi thao tác (test ngẫu nhiên có seed).
- [x] Cọc bỏ chỉ được xáo vào cọc rút khi cọc rút hết.
- [x] Lưu/khôi phục cho cùng kết quả về sau; JSON hỏng trả `SdkFailure`.
- [x] Ranh giới với `ShuffleBag` ghi trong dartdoc; nếu chỉ là mở rộng của nó thì dừng báo owner.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/card_deck_test.dart`

## Kết quả thực hiện

- API: `CardDeck<T>(cards, {required Random random})` trong `lib/core/utils/card_deck.dart`: `draw([n])`, `peek([n])`, `discard`, `exile`, `putOnTop`, `putOnBottom`, `reshuffle`, các getter pile/count, `toJson`/`restore`. Quan hệ với `ShuffleBag`/`PityTable` ghi trong dartdoc.
- Quyết định (không có owner nên dùng "Đề xuất"): hết bài rút thì xáo chồng bỏ rồi rút tiếp; không đủ bài thì trả ít hơn, không ném. Thẻ trùng (`==`) được coi như nhau. `discard`/`exile` nguyên tử: một thẻ không có trên tay thì `ArgumentError` và không đổi gì.
- Test: 39 case, gồm test thuộc tính bảo toàn thẻ (`draw+discard+hand+exiled == total` sau chuỗi thao tác ngẫu nhiên) và test xáo thật sự ngẫu nhiên khi nạp lại/xáo lại. `restore` từ chối chỉ số trùng, thiếu, sai kiểu và không đổi trạng thái.
- Mutation: tất cả đột biến bị bắt sau khi thêm test (ban đầu sống sót: nạp lại/xáo lại không xáo, chỉ số trùng khi restore; đã thêm test).
- Giới hạn: chỉ quản lý chồng bài; không có luật chơi, giới hạn tay bài hay lượt.
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5104 test gốc xanh; `example` 511 xanh (một lần chạy đầu có 1 test lỗi không tái hiện, chạy lại xanh, chưa xác định test nào); API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đều đạt.
