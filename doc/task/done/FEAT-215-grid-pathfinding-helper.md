---
id: FEAT-215
title: "Grid + pathfinding helper thuần Dart (BFS/A*) cho game lưới"
type: feature
layer: lib/core
priority: P3
effort: M
source: "Đề xuất của Claude 2026-11-23, owner chọn đưa vào backlog"
---

Khối dựng chung cho game lưới (tower defense, puzzle, roguelike): kit có `match3_engine` nhưng không có tìm đường/lưới tổng quát. Quét `lib` không thấy pathfinding/A*/BFS nào.

## Phạm vi đề xuất

- `Grid<T>` nhỏ (kích thước, ô đi được, láng giềng 4/8 hướng) thuần Dart, không import Flutter.
- `findPath` BFS và A* (heuristic Manhattan/Chebyshev), chi phí ô tuỳ chọn, trả `null` khi không có đường; deterministic (tie-break rõ ràng, không phụ thuộc thứ tự hash).
- Validate tham số bằng `ArgumentError` ở constructor (ENH-85); input không tin cậy dùng `SdkResult`.
- Test: lưới rỗng, bị chặn, đường duy nhất, nhiều đường cùng chi phí (kết quả ổn định), lưới lớn có trần chi phí; mutation check.

## Không làm

Không vật lý, không tilemap loader (đã có `tiled_terrain_collision`), không UI. Cần cập nhật snapshot API gate và CHANGELOG khi thêm export.

## Câu hỏi mở

Có cần Dijkstra/chi phí địa hình ngay từ bản đầu, hay chỉ BFS + A* đơn giản.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API `Grid<T> + findPath (BFS, A*)` (chữ ký, lỗi, biên) trong "Kết quả thực hiện"; trả lời các "Câu hỏi mở" (nếu chưa có owner trả lời, dùng "Đề xuất" ghi trong task và nêu rõ).
- [x] 2. Viết test TRƯỚC (đỏ) cho các trường hợp biên liệt kê trong Phạm vi, rồi viết cài đặt thuần Dart (không import Flutter).
- [x] 3. Chốt tie-break deterministic (thứ tự láng giềng cố định) và ghi vào dartdoc; chốt có Dijkstra/chi phí địa hình ở bản đầu hay không (đề xuất: không).
- [x] 4. Test hiệu năng/độ phức tạp: lưới 200x200 có đường, và lưới bị chặn hoàn toàn trả `null` trong thời gian hợp lý (đặt trần số ô duyệt).
- [x] 5. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 6. Mutation check: phá logic chính, test phải đỏ, rồi khôi phục (dùng python/Edit, không dùng sed trên macOS).
- [x] 7. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check` (export công khai mới); ghi CHANGELOG `## Unreleased`.
- [x] 8. Chạy cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả, chuyển file sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Trả `null` khi không có đường; đường ngắn nhất đúng trên các lưới mẫu.
- [x] Nhiều đường cùng chi phí cho kết quả ổn định giữa các lần chạy.
- [x] Không import Flutter.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils`

## Kết quả thực hiện (2026-12-06)

- API (`core/utils/grid_pathfinding.dart`, thuần Dart): `GridPoint(x, y)` (cột, hàng; owner chốt kiểu này thay cho số thứ tự ô), `Grid<T>` (`generate`/`filled`/`fromRows`, `contains`, `[]`, `[]=`, tối đa `Grid.maxCells` = 4.000.000 ô), `findPathBfs` và `findPathAStar` (`isWalkable`, `GridNeighbors.four|eight`). Chỉ BFS + A* với mỗi bước tốn 1, không có chi phí địa hình (owner chốt, như đề xuất).
- Kết quả: `SdkSuccess(path)` gồm cả hai đầu; `SdkSuccess(null)` khi không có đường (kể cả điểm đầu/đích trên ô bị chặn, vì là tình huống game); `SdkFailure(validation)` khi điểm đầu/đích nằm ngoài lưới. Kích thước sai, vượt trần ô, hàng lệch độ dài là `ArgumentError` ngay khi dựng lưới.
- Tie-break cố định: thứ tự láng giềng (lên, phải, xuống, trái rồi bốn đường chéo) và thứ tự thêm vào hàng đợi của A*; cùng lưới luôn cho cùng đường. Đường chéo không được cắt góc tường (cả hai ô bên cạnh phải đi được).
- Test: 55 test: BFS và A* cùng độ dài trên 200 lưới ngẫu nhiên có hạt giống cố định (cả 4 và 8 hướng, kiểm có ít nhất 100 ca có đường), lưới 200x200 có đường, mê cung ngoằn ngoèo, đích bị bịt kín trả null trong thời gian giới hạn, A* thăm ít ô hơn BFS. Một số 17 tôi tự đếm trong test sai (đúng là 11); đã kiểm bằng chương trình BFS Python viết riêng, không dùng mã đang test.
- Mutation check: 14 đột biến. Một đột biến (BFS không đánh dấu ô đã thăm) làm test treo vô hạn nên sau đó chạy mọi đột biến với `--timeout`. Hai đột biến chỉ đổi khối lượng việc của A* (so sánh `>=` thành `>` và bỏ qua mục cũ trong hàng đợi) KHÔNG bị bắt: mô hình độc lập cho thấy kết quả và độ dài đường giống hệt, chỉ khác số lần thăm; hai kiểm này là phòng thủ cho trường hợp thêm chi phí bước sau này, đã ghi vào mã. Có thêm test giới hạn số lần thăm (15000, đo thật 14160 trên lưới mở 60x60 bốn hướng), chỉ chặn việc A* bị viết lại thăm nhiều hơn hẳn; nó không bắt hai đột biến trên vì chúng không đổi số lần thăm trên lưới đơn vị. Hai đột biến đó vẫn sống sót, và lý do đã nêu ở trên.
- Chỉ kiểm bằng test host (thuần Dart, không cần thiết bị).
- Cổng: analyze root + example sạch; 4541 test root + 483 test example đạt; API `unchanged` sau snapshot; 5 quality-gate + `dartdoc_coverage_check` sạch. Golden từ workflow Linux (chạy 47612949335).
