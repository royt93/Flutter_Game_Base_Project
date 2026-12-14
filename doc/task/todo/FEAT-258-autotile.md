---
id: FEAT-258
title: "Autotile: từ ô kề (4 hoặc 8 hướng) tính chỉ số gạch cho tường/đường nối, dùng Grid có sẵn"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-14 (sau đợt FEAT-248..255), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<T>`, `GridPoint`, `generateMaze` (ra `Grid<bool>`), `findPathBfs`. KHÔNG có cách đổi 'ô này nối với ô nào xung quanh' thành chỉ số gạch để vẽ tường nối góc.

## Rủi ro đã nêu

Mỗi bộ gạch đánh số khác nhau (16 ô kiểu 4 bit, 47 ô kiểu 8 bit rút gọn, bố cục Tiled/RPG Maker khác nhau). Chỉ làm PHẦN TÍNH MẶT NẠ bit chuẩn và bảng rút gọn 8 bit về 47 trường hợp; ánh xạ mặt nạ sang ảnh cụ thể là việc của game. Không vẽ gì.

## Phạm vi đề xuất

- `autotileMask4(grid, point, {isSolid})` trả số 0..15 với bit lần lượt là trên, phải, dưới, trái (thứ tự cố định, ghi trong dartdoc); ô ngoài lưới tính là đặc hoặc rỗng theo tham số `outside`.
- `autotileMask8(...)` trả 0..255 (thêm 4 chéo) và `reduceMask8(mask)` bỏ bit chéo khi một trong hai cạnh kề rỗng (chuẩn 47 trường hợp).
- `autotileGrid4/8(grid, {isSolid})` trả `Grid<int>` cùng cỡ.
- Điểm ngoài lưới là `SdkFailure` kiểu `validation`.
- Test: ô đơn lẻ, đường ngang/dọc, góc, chữ T, giao nhau, mép lưới với `outside` cả hai giá trị, lưới 1x1, bảng 47 trường hợp (đếm đúng số giá trị khác nhau), so với bản vét cạn viết độc lập.

## Câu hỏi mở

Ô ngoài lưới là đặc hay rỗng. Đề xuất: tham số `outside` bắt buộc, không có mặc định để game phải chọn (tường ở mép bản đồ thường là đặc).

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

- `flutter test test/core/utils/autotile_test.dart`
