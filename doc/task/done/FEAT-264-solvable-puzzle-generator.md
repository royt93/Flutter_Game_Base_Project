---
id: FEAT-264
title: "Bộ sinh sliding puzzle có đường giải chắc chắn dùng Grid và SeededRandom"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<T>`, `SeededRandom`, `findPathBfs`/`findPathAStar` và `UndoStack`, nhưng chưa có bộ sinh puzzle trượt ô với đường giải được chứng nhận.

## Rủi ro đã nêu

Không sinh board ngẫu nhiên rồi chạy solver-until-solvable: không gian trạng thái tăng giai thừa. Sinh ngược từ goal qua các nước hợp lệ để mọi kết quả giải được theo construction; không thêm solver mới.

## Phạm vi đề xuất

- Thuần Dart. `SlidingPuzzleGenerator({required size, required seed, scrambleMoves})` sinh grid NxN gồm 0 (ô trống) và 1..N²-1; `size` giới hạn 2..5.
- Sinh từ board đích bằng các nước đi hợp lệ có seed; không undo ngay nước trước nếu còn lựa chọn; cùng seed/config cho cùng kết quả. Nếu trả cả scramble/reverse solution, không gọi đó là lời giải tối ưu.
- Config runtime sai trả `SdkFailure.validation`; không có retry loop không giới hạn.
- Test: permutation đúng, mọi board giải được bằng replay ngược chuỗi sinh, seed tất định, không no-op, size/steps biên; không gọi solver duyệt state-space.

## Câu hỏi mở

Độ khó theo số nước hay preset? Đề xuất: `scrambleMoves` rõ ràng; không khẳng định số nước = độ khó vì nước có thể triệt tiêu.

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

- `flutter test test/core/utils/solvable_puzzle_generator_test.dart`

## Kết quả thực hiện

- API: `SlidingPuzzleGenerator.generate({required size, required seed, scrambleMoves})` trả `SdkResult<SlidingPuzzle>`; cấu hình sai trả `SdkFailure.validation`. `SlidingPuzzle` chỉ được tạo từ generator, chứa `board`, `empty`, `scramble`, `solution`, `size`, `scrambleMoves` thực tế.
- Bảng đích: 1..N²-1, 0 theo thứ tự hàng; hướng biểu diễn chuyển động của ô trống. Cỡ 2..5, số nước yêu cầu 0..10000, mặc định `size² * 10`; không đảo ngay nước trước. Lời giải là chuỗi xáo đảo thứ tự và đảo hướng, không hứa tối ưu hay độ khó.
- Owner chọn qua AskUserQuestion: nếu xáo dương quay về bảng đích, thêm đúng một nước hợp lệ thay vì trả lỗi hoặc thử lại. Do đó số nước thực tế có thể hơn yêu cầu một (tối đa 10001); yêu cầu 0 nước vẫn trả bảng đã giải. Test bàn 2×2 ghim chu kỳ 12, 24 và 9996 nước cùng lời giải và chuỗi xáo phát lại được.
- Grid trả về vẫn là `Grid<int>` sửa được như API hiện có; thay đổi grid sẽ làm mất hiệu lực lời giải được chứng nhận. Điều này ghi trong dartdoc; các danh sách nước là bất biến.
- Test: 12 case; giải lại 200 bảng (4 kích thước × 50 seed), kiểm chuỗi xáo hợp lệ và không đảo tức thì, 400 cấu hình xáo dương luôn chưa giải, permutation/chiều rộng/chiều cao/ô trống, số nước và cấu hình biên. Bốn bảng mẫu với seed 0, 42, -7, 123 được tính độc lập bằng Python rồi ghim trong test. Test mới về chu kỳ đã đỏ trước khi sửa.
- Kiểm tra mutant: 25 lượt đầu có 2 sống sót. Một là kiểm danh sách sau khi bỏ nước đảo ngược (thừa vì bàn tối thiểu 2×2 luôn có ít nhất hai nước), đã bỏ. Một là tăng chiều cao lưới, thêm kiểm `height == size` và chạy lại bắt được. Sau thay đổi thêm một nước, chạy 11 mutant riêng (bỏ/thêm sai nước, sai bảng đích, giới hạn, seed, lời giải, chiều cao), đều bị bắt. Tổng 37 lượt chạy, không tính kiểm thử đỏ thông thường; mọi lượt có timeout, mã được khôi phục.
- Cổng cuối: `flutter analyze` sạch; 5481 test gốc đạt (không chạy golden macOS), API check, dartdoc và năm quality gate đạt. Không đổi giao diện/example nên không chạy thiết bị hay bộ test example cho mục này.
