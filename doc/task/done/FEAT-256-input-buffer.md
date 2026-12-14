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

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [x] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [x] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/input_buffer_test.dart`

## Kết quả thực hiện

- API (`lib/core/utils/input_buffer.dart`): `InputBuffer({required windowMs})` với `press`, `has`, `consume`, `clear`; `CoyoteTimer({required graceMs, grounded = true})` với `leaveGround`, `landed`, `canJump`, `consumeJump`, `isGrounded`. Hai lớp dùng chung một quy tắc thời gian.
- Khác bản nháp: thời gian truyền vào từng lệnh gọi dưới dạng `nowMs` (giống `ComboTracker`), không có hàm đồng hồ trong hàm dựng, nên không cần `FakeClock`. Dùng "Đề xuất": chỉ nhớ lần bấm mới nhất. Thời gian đi LÙI (tạm dừng/khôi phục) coi như không trôi qua, KHÔNG ném lỗi, để vòng lặp game không sập vì đồng hồ của chính nó (khác `ComboTracker` vốn ném); thời gian âm là `ArgumentError`.
- Quy tắc: cửa sổ và ân hạn tính cả biên (`<=`); cửa sổ 0 chỉ tính trong cùng một mili giây; `consumeJump` dùng hết cú nhảy nên nhảy từ mặt đất không mở cửa sổ coyote, và không có cú nhảy thứ hai trước `landed()`; `leaveGround` khi đã ở trên không không làm mới ân hạn; khởi tạo trên không (`grounded: false`) không cho nhảy đến lần `landed()` đầu tiên.
- Lỗi thật tìm thấy bằng test, đã sửa: khởi tạo trên không vẫn cho nhảy ở mili giây 0 vì mốc rời mặt đất mặc định là 0; nay dùng `null` cho "chưa từng rời mặt đất".
- Test: 26 case, gồm hai mô hình tham chiếu đơn giản chạy 300 chuỗi ngẫu nhiên mỗi lớp và một test ghép hai lớp.
- Mutation: 30 đột biến ở lần chạy đầu, rồi chạy lại 4 đột biến lân cận sau khi xoá dòng thừa (neo đổi); 0 sống sót cuối cùng. Một đột biến ban đầu sống sót là mã thừa (quên press đã hết hạn: thời gian chỉ đi tới nên hết hạn là hết hạn mãi), đã xoá dòng đó.
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5235 test gốc xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Không đổi `example/`.
