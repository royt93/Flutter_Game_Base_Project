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

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter, trừ khi ghi khác). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, tương đương, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [x] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [x] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/hex_grid_test.dart`

## Kết quả thực hiện

- API (`lib/core/utils/hex_grid.dart`): `HexPoint(q, r)` (axial, bất biến, `==`/`hashCode`, `toString`) với `neighbors()`, `distanceTo`, `lineTo` (trả `SdkResult<List<HexPoint>>`), hằng `directions`, `maxCoordinate` (2^30), `maxLineLength` (2^20); `HexLayout({pointy, size})` với `toPixel` và `fromPixel` (trả `SdkResult<HexPoint>`).
- Dùng "Đề xuất": axial (q, r), cả hai kiểu pointy-top và flat-top qua `HexLayout`, `+r` đi xuống như trục y của màn hình. Thứ tự sáu láng giềng cố định, theo chiều kim đồng hồ trên màn hình từ `(+1, 0)`. Tâm ô `(0, 0)` ở pixel `(0, 0)`, `size` là khoảng cách từ tâm đến đỉnh. Không lưu ô, không vẽ, không tìm đường (ghép với `findPathWeighted` trên kho ô của game).
- Biên: hàm dựng `HexPoint` ném `ArgumentError` khi |q| hoặc |r| vượt 2^30; điểm sinh ra từ `neighbors`/`lineTo` sát mép được phép vượt vài đơn vị (toán số nguyên 64 bit vẫn đúng, test ở 2^30). `HexLayout` ném `ArgumentError` khi `size` không dương hữu hạn. `fromPixel` với NaN, vô hạn, hoặc xa đến mức ô vượt 2^30 là `SdkFailure` kiểu `validation` (kiểm cả hai trục: kiểu flat-top cần kiểm r riêng, đã bổ sung test sau khi đột biến lộ ra). `lineTo` dài hơn 2^20 ô là `validation`; đường ngược lại có thể chọn ô khác ở chỗ đường thật đi đúng dọc cạnh (không hứa đối xứng), mặc dù ví dụ ghim được cho thấy hai chiều đều ra cùng một đường.
- Test: 26 case. Giá trị tính tay (khoảng cách, láng giềng gốc, toạ độ pixel cả hai kiểu, đường thẳng ngắn, đường chạy đúng dọc cạnh); khoảng cách khớp số bước của một BFS qua láng giềng viết riêng; đối xứng, tam giác; `toPixel`/`fromPixel` khứ hồi cho 51x51 ô x 3 cỡ x 2 kiểu; mọi điểm trong vòng tròn nội tiếp thuộc đúng ô; `fromPixel` khớp ô có tâm gần nhất (kiểm bằng cách thử các ô xung quanh, vì ô lục giác chính là vùng gần tâm nhất) trên 4000 điểm x 2 kiểu; mỗi ô của `lineTo` là ô gần đường thẳng pixel nhất; độ dài và liền kề trên 1500 cặp; giới hạn cụ thể 2^30 và 1048576.
- Mutation: 51 đột biến, rồi 10 chạy lại sau khi sửa. Sống sót lần đầu có 5 thiếu test (giới hạn dòng viết bằng hằng số, ca nudge=0 cần một đường dọc cạnh, trục r của flat-top, giá trị NaN) đã bổ sung và bị bắt; 1 mã thừa (`isFinite` trước khi tính, vì NaN và vô hạn đã không qua phép so sánh sau) đã xoá. CÒN SỐNG SÓT 5 (tương đương, giải thích): `nudge` hai lần cho r, không nudge cho đầu cuối, và hai đột biến `>` thành `>=` trong làm tròn cube chỉ khác nhau ở các điểm hoà chính xác mà kết quả vẫn là một ô hợp lệ và đường vẫn thoả mọi tính chất kiểm; cộng một đột biến thêm kiểm tra `isFinite` thừa.
- Chưa làm: vòng, vùng, xoay, lưới chữ nhật (offset), vẽ sáu đỉnh, toạ độ cube công khai (có thể thêm nếu cần).
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5436 test gốc xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Không đổi `example/`.
