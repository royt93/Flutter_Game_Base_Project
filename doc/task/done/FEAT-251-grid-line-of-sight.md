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

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Đối chiếu `visibleCells` với một bản vét cạn (kiểm `hasLineOfSight` cho từng ô trong bán kính).
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Gốc luôn thấy chính nó, tường chắn nằm trong tập thấy nhưng ô phía sau thì không.
- [x] `visibleCells` khớp với `hasLineOfSight` từng ô (test vét cạn nhiều lưới ngẫu nhiên có seed).
- [x] Điểm ngoài lưới là `SdkFailure` kiểu `validation`.
- [x] Quy ước đối xứng và mép tường nằm trong dartdoc.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/grid_line_of_sight_test.dart`

## Kết quả thực hiện

- API (`lib/core/utils/grid_line_of_sight.dart`): `lineBetween(a, b)` -> `SdkResult<List<GridPoint>>`; `hasLineOfSight(grid, from, to, {isOpaque})` -> `SdkResult<bool>`; `visibleCells(grid, origin, {radius, isOpaque})` -> `SdkResult<Set<GridPoint>>`; hằng `maxLineLength` (2^20) và `maxVisibleRadius` (128).
- Dùng "Đề xuất": KHÔNG cam kết đối xứng, ghi trong dartdoc và có test ghim một trường hợp thật ((0,0)->(1,2) đi qua (1,1), chiều ngược lại đi qua (0,1)); tìm thấy 352 cặp bất đối xứng trong lưới 6x6.
- Quy ước: hai ô đầu mút không bao giờ chắn (thấy được bức tường mình nhìn, đứng trong tường vẫn nhìn ra, hai ô kề nhau luôn thấy nhau); đường đi qua tâm ô nên đường sát góc tường tuỳ ô Bresenham chọn. `visibleCells` là hình VUÔNG quanh gốc (không phải tròn), mỗi ô kiểm bằng đúng `hasLineOfSight` nên hai hàm luôn khớp. Khác bản nháp: không có "raycast tới vành"; cách này đơn giản hơn và khớp tuyệt đối với `hasLineOfSight`.
- Giới hạn: tọa độ trong +/-2^30, đường dài tối đa 2^20 ô, bán kính 0..128 (chi phí ~ số ô hình vuông x khoảng cách); vượt là `SdkFailure` kiểu `validation`, không ném.
- Test: 30 case. Bresenham kiểm bằng thuộc tính (3000 cặp ngẫu nhiên: đúng đầu mút, đúng độ dài, ô liên tiếp kề nhau, mỗi ô cách đường thật <= 0.5) cộng các đường tính tay ở nhiều góc phần tám; `visibleCells` đối chiếu vét cạn với `hasLineOfSight` trên 120 lưới ngẫu nhiên có seed; lưới không tường thì thấy hết.
- Mutation: 36 đột biến. 7 đột biến làm đường đi lạc xa đích (vòng lặp vô hạn, ăn bộ nhớ) KHÔNG chạy, vì chúng treo thay vì sai kết quả; lần chạy đầu bị hệ thống tắt vì bộ nhớ và để lại một dòng đột biến trong mã, đã khôi phục từ bản đã stage và kiểm `git diff` rỗng. 29 đột biến còn lại: 4 sống sót lần đầu (luật hoà `e2 <= dx` khi đường đi đúng giữa hai ô; ba biên toạ độ +/-2^30 bị che bởi giới hạn độ dài), đều là thiếu test, đã thêm, chạy lại 0 sống sót.
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5134 test gốc xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Không đổi `example/` nên không chạy lại bộ test example.
