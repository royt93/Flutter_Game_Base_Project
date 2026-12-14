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

- `flutter test test/core/utils/autotile_test.dart`

## Kết quả thực hiện

- API (`lib/core/utils/autotile.dart`): `autotileMask4`, `autotileMask8` (trả `SdkResult<int>`), `autotileGrid4`, `autotileGrid8` (trả `Grid<int>`), `reduceMask8(int)`. Tham số `isSolid` và `outside` đều bắt buộc.
- Quyết định của owner (AskUserQuestion 2026-12-14): `outside` là tham số BẮT BUỘC, không có mặc định, để game tự chọn mép bản đồ là tường hay trống.
- Quy ước bit (ghi trong dartdoc): mặt nạ 4 bit là Bắc 1, Đông 2, Nam 4, Tây 8; mặt nạ 8 bit đi theo chiều kim đồng hồ từ Bắc: Bắc 1, Đông-Bắc 2, Đông 4, Đông-Nam 8, Nam 16, Tây-Nam 32, Tây 64, Tây-Bắc 128. Mặt nạ của một ô KHÔNG xét chính ô đó. `reduceMask8` chỉ giữ bit chéo khi cả hai cạnh kề đều đặc; 256 mặt nạ rút về đúng 47 giá trị (đã kiểm độc lập bằng Python trước khi viết test và trong test).
- Test: 17 case. Giá trị tính tay (chữ thập, góc với `outside` cả hai giá trị, lưới 1x1, từng hướng đặt bit đúng chỗ, kiểu ô tuỳ ý), `reduceMask8` (giá trị biết trước, đúng 47 giá trị, lũy đẳng, không thêm bit, mặt nạ nhìn giống nhau thì rút giống nhau), bản tham chiếu viết riêng với tên hướng rõ ràng trên 100 bản đồ ngẫu nhiên, hai ô đặc kề nhau trỏ vào nhau, lưới đầu vào không đổi, điểm ngoài lưới là `validation`.
- Mutation: 44 đột biến, 0 sống sót thật. Một đột biến "sống sót" (`1 << (i + 1) >> 1`) bằng đúng `1 << i`, tức là đột biến tương đương do tôi viết ra, bỏ qua.
- Chưa làm: ánh xạ mặt nạ sang ảnh gạch (thuộc game, mỗi bộ gạch đánh số khác nhau); bố cục 47 ô theo từng công cụ (Tiled, RPG Maker) không có.
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5309 test gốc xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Không đổi `example/`.
