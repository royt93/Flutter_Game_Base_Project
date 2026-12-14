---
id: FEAT-261
title: "Lưới lục giác: toạ độ axial, láng giềng, khoảng cách, đường thẳng và đổi sang pixel"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất của Claude 2026-12-14 (sau 0.14.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

`Grid<T>`/`GridPoint` là lưới vuông. KHÔNG có lưới lục giác (hex) nào, nên game hex phải tự viết toán toạ độ, vốn dễ sai ở dấu và làm tròn.

## Rủi ro đã nêu

Dễ phình thành thư viện hex đầy đủ (vùng, xoay, vòng, bản đồ ô). Chỉ làm phần toán toạ độ: một kiểu toạ độ, láng giềng, khoảng cách, đường thẳng, đổi pixel hai chiều. Không vẽ, không lưu ô, không pathfinding (game tự ghép với `findPathWeighted` nếu cần).

## Phạm vi đề xuất

- `HexPoint(q, r)` (toạ độ axial, bất biến, `==`/`hashCode`), `neighbors()` (6 hướng, thứ tự cố định), `distanceTo(other)`, `HexPoint.lineTo(other)` (nội suy cube rồi làm tròn, danh sách ô từ đầu đến cuối).
- Đổi pixel: `HexLayout({pointy: bool, size})` với `toPixel(HexPoint)` và `fromPixel(x, y)` (làm tròn về ô gần nhất đúng cả mép).
- Giới hạn toạ độ (|q|, |r| trong khoảng an toàn tránh tràn) và `size > 0` hữu hạn; sai là `ArgumentError` cho tham số dựng, `SdkFailure` cho dữ liệu ngoài.
- Test: giá trị tính tay (khoảng cách, láng giềng của gốc, đường thẳng ngắn), `toPixel`/`fromPixel` khứ hồi trên nhiều ô và điểm lệch trong ô, `distanceTo` đối xứng và bất đẳng thức tam giác, đường thẳng luôn liền kề và đúng độ dài `distance + 1`, so với bản vét cạn cube-coordinate viết riêng.

## Câu hỏi mở

Quy ước toạ độ (axial q,r; pointy-top hay flat-top; hướng nào là +r). Đề xuất: axial, cả hai kiểu pointy/flat qua `HexLayout`, +r đi xuống (khớp trục y của màn hình).

## Các bước (mỗi bước một commit, tick khi xong)

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter, trừ khi ghi khác). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, tương đương, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [ ] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [ ] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/hex_grid_test.dart`
