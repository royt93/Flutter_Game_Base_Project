---
id: FEAT-251
title: "Tầm nhìn trên lưới: Bresenham (đường thẳng giữa hai ô) và vùng nhìn (FOV), dùng Grid có sẵn"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất của Claude 2026-12-13 (sau 0.12.0 và đợt FEAT-240..247), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<T>`, `GridPoint`, `findPathBfs`, `findPathAStar`, `floodFill`, `generateMaze`. KHÔNG có đường thẳng giữa hai ô (Bresenham), kiểm tra tầm nhìn, hay vùng nhìn (field of view).

## Rủi ro đã nêu

Thuật toán FOV có nhiều biến thể (bóng đổ đệ quy, raycast, mở rộng); các cách cho kết quả hơi khác nhau ở mép tường. Phải chọn MỘT, ghi rõ quy ước và đừng hứa 'đúng chuẩn'.

## Phạm vi đề xuất

- `lineBetween(GridPoint a, GridPoint b) -> List<GridPoint>` (Bresenham, đối xứng được ghi rõ: a->b và b->a có cho cùng tập ô hay không), `hasLineOfSight(grid, a, b, {isOpaque})`.
- `visibleCells(grid, origin, {radius, isOpaque}) -> Set<GridPoint>` bằng raycast tới mọi ô trên vành bán kính (đơn giản, dễ kiểm), gồm cả ô tường đầu tiên chắn; gốc luôn thấy chính nó.
- Kết quả `SdkResult` cho điểm ngoài lưới; không ném.
- Test: đường ngang, dọc, chéo, một ô, tường chắn, tường sát gốc, bán kính 0, lưới 1x1, so với bản vét cạn đếm ô đối với bán kính nhỏ, hai chiều đối xứng nếu đã cam kết.

## Câu hỏi mở

Có cần đối xứng (A thấy B thì B thấy A). Đề xuất: KHÔNG cam kết đối xứng, ghi rõ trong dartdoc; game cần thì tự dùng cả hai chiều.

## Các bước (mỗi bước một commit, tick khi xong)

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Đối chiếu `visibleCells` với một bản vét cạn (kiểm `hasLineOfSight` cho từng ô trong bán kính).
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Gốc luôn thấy chính nó, tường chắn nằm trong tập thấy nhưng ô phía sau thì không.
- [ ] `visibleCells` khớp với `hasLineOfSight` từng ô (test vét cạn nhiều lưới ngẫu nhiên có seed).
- [ ] Điểm ngoài lưới là `SdkFailure` kiểu `validation`.
- [ ] Quy ước đối xứng và mép tường nằm trong dartdoc.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/grid_line_of_sight_test.dart`
