---
id: FEAT-256
title: "InputBuffer: nhớ một lần bấm trong N ms và coyote time (nhảy trễ sau khi rời mép) cho game hành động"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-14 (sau đợt FEAT-248..255), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Quét `lib`: không có bộ đệm đầu vào hay coyote time. Có `ComboTracker` (chuỗi thao tác theo thời gian) và `throttled` (chặn bấm dồn), cả hai không giải bài toán 'bấm sớm một chút vẫn tính'.

## Rủi ro đã nêu

Dễ phình thành hệ thống điều khiển đầy đủ (ánh xạ phím, nhiều hành động). Chỉ làm HAI mốc thời gian có đồng hồ tiêm vào (`FakeClock` có sẵn dùng cho test), không đọc thiết bị, không phụ thuộc Flutter.

## Phạm vi đề xuất

- `InputBuffer({required Duration window, required nowMs})`: `press()` ghi một lần bấm, `consume()` trả `true` đúng một lần nếu còn trong cửa sổ rồi xoá, `clear()`; cửa sổ 0 nghĩa là không đệm.
- `CoyoteTimer({required Duration grace})`: `leaveGround()`, `landed()`, `canJump(now)` đúng trong thời gian ân hạn sau khi rời mặt đất, `consumeJump()` để không nhảy hai lần.
- Đồng hồ là hàm `int Function()` mili giây do người gọi cấp (game dùng thời gian game, không dùng `DateTime.now()`).
- Test: bấm sớm trong/ngoài cửa sổ, hai lần bấm chỉ tiêu một, bấm rồi xoá, rời mép rồi nhảy đúng biên ân hạn (bằng, lớn hơn một mili giây), hạ cánh làm mới, đồng hồ đi lùi không làm hỏng, tham số sai là `ArgumentError`.

## Câu hỏi mở

Có cho phép nhiều lần bấm xếp hàng hay chỉ nhớ lần mới nhất. Đề xuất: chỉ nhớ lần mới nhất (một vị trí), đơn giản và đủ cho nhảy/tấn công.

## Các bước (mỗi bước một commit, tick khi xong)

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [ ] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [ ] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/input_buffer_test.dart`
