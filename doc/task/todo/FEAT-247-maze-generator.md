---
id: FEAT-247
title: "Bộ tạo mê cung và vùng nối (Maze + flood fill) thuần Dart, seeded, dùng lại Grid của FEAT-215"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất của Claude 2026-12-08 (sau đợt 0.12.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<T>`, `GridPoint`, `findPathBfs`, `findPathAStar` (FEAT-215, 0.11.0). KHÔNG có bộ tạo mê cung hay flood fill (đếm vùng nối, chọn ô xa nhất).

## Rủi ro đã nêu

Ngách hẹp, chưa có yêu cầu thật; làm cuối. Giới hạn kích thước (cùng trần 4.000.000 ô như `Grid`) để không treo máy. Không thêm vẽ hay game: chỉ dữ liệu.

## Phạm vi đề xuất

- `generateMaze({required int width, required int height, required Random random, MazeAlgorithm algorithm = recursiveBacktracker}) -> SdkResult<Grid<bool>>` (true = đi được, tường giữa các ô); đảm bảo mọi ô đi được đều nối với nhau (mê cung hoàn hảo, không có vòng); cùng seed cùng mê cung.
- `floodFill(grid, start, {diagonal})` trả tập ô nối được; `connectedRegions(grid)`; `farthestCell(grid, from)` (ô xa nhất theo BFS, để đặt đích).
- Test: mọi ô đi được đều tới được từ ô bất kỳ (kiểm bằng `findPathBfs`), không vòng (số cạnh = số ô - 1), cùng seed cùng kết quả, kích thước 1x1 / chiều bằng 0 / quá trần trả `SdkFailure`, hai thuật toán nếu có đều thoả các tính chất trên.

## Câu hỏi mở

Một hay nhiều thuật toán. Đề xuất: chỉ một (recursive backtracker, có vòng lặp rõ ràng không đệ quy sâu để tránh tràn ngăn xếp với lưới lớn), thêm cái khác khi có nhu cầu.

## Các bước (mỗi bước một commit, tick khi xong)

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Dùng vòng lặp có ngăn xếp tường minh, không đệ quy (lưới lớn tràn ngăn xếp).
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check, chạy từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn), baseline phải xanh trước; đột biến sống sót phải được giải thích (thiếu test hay mã thừa).
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai (`tool/dartdoc_coverage_check.dart`).
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Mọi mê cung sinh ra là cây khung của lưới ô (nối hết, không vòng), kiểm với nhiều seed và kích thước.
- [ ] Lưới lớn (ví dụ 1000x1000) sinh được mà không tràn ngăn xếp.
- [ ] Cùng seed cùng kết quả; tham số sai trả `SdkFailure`/`ArgumentError` đúng loại.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/maze_generator_test.dart test/core/utils/grid_pathfinding_test.dart`
