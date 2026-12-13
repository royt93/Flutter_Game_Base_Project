---
id: FEAT-242
title: "Va chạm thuần Dart: AABB, vòng tròn và đoạn thẳng (giao nhau, điểm chạm, quét hộp), cho game không dùng Flame"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất của Claude 2026-12-08 (sau đợt 0.12.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Grep trong `lib`: không có lớp AABB/hitbox/va chạm hình học thuần. Chỉ có `tiled_terrain_collision.dart` (va chạm với bản đồ Tiled, gắn với Flame) và Flame có sẵn hệ va chạm riêng.

## Rủi ro đã nêu

Flame đã có va chạm, nên giá trị chỉ nằm ở game tự vẽ (CustomPainter) hoặc logic cần chạy ngoài Flame và trong test host. Dễ phình thành engine vật lý. Chỉ làm kiểm tra giao nhau và điểm chạm, KHÔNG có vận tốc, phản xạ hay giải quyết chồng lấn.

## Phạm vi đề xuất

- Kiểu giá trị bất biến `Aabb(left, top, right, bottom)` và `Circle(cx, cy, r)` (không dùng `dart:ui` để chạy được thuần Dart): `intersects`, `contains(x, y)`, `overlapDepth` (độ chồng nhỏ nhất, để game tự đẩy ra), giao AABB-vòng tròn, đoạn thẳng với AABB (`Segment.hits(Aabb)` trả điểm vào đầu tiên hoặc null).
- `sweepAabb(moving, dx, dy, obstacle)`: hộp di chuyển dọc một vector có chạm hộp tĩnh không, và ở phần nào của quãng đường (0..1), để chống xuyên tường khi tốc độ lớn.
- Test biên: chạm mép (bằng nhau) tính là giao hay không (ghi rõ một quy ước và dùng thống nhất), hộp suy biến (rộng 0), tọa độ NaN/vô cực (`ArgumentError`), quét đúng đến sát mép, vận tốc lớn không xuyên tường mỏng.

## Câu hỏi mở

Chạm mép có tính là giao nhau không. Đề xuất: không (giao nhau khi chồng lấn thực sự, diện tích > 0), vì tránh kẹt khi hai vật nằm sát nhau; ghi trong dartdoc.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Đối chiếu kết quả `sweepAabb` với một bản vét cạn từng bước nhỏ trong test để bắt lỗi làm tròn.
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check, chạy từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn), baseline phải xanh trước; đột biến sống sót phải được giải thích (thiếu test hay mã thừa).
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai (`tool/dartdoc_coverage_check.dart`).
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Quy ước chạm mép được ghi và có test hai phía.
- [x] `sweepAabb` không để vật tốc độ lớn xuyên qua tường mỏng (test với bản vét cạn).
- [x] Giá trị NaN/vô cực bị từ chối bằng `ArgumentError`.
- [x] Không có vận tốc, phản xạ hay vật lý trong API công khai.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/collision_shapes_test.dart`

## Kết quả thực hiện

- API: `CollisionBox` (từ `LTRB`, `fromLTWH`, `fromCenter`), `CollisionCircle`, `CollisionSegment`, `CollisionPush`; `intersects`, `intersectsCircle`, `intersectsBox`, `contains`, `pushOutOf`, `CollisionSegment.firstHit`, hàm `sweepBox`. Tên có tiền tố `Collision` để khỏi trùng `Rect`/`Circle`/`Segment` của Flutter và Flame. Không `dart:ui`, không vận tốc, phản xạ hay vật lý.
- Quy ước (đúng "Đề xuất" của task): chạm mép KHÔNG phải va chạm; hộp suy biến (rộng hoặc cao 0) không bao giờ giao nhau; điểm nằm trong hộp khi `left <= x < right` và `top <= y < bottom` (điểm trên cạnh chung thuộc đúng một hộp); điểm trong vòng tròn khi gần hơn bán kính. NaN hay vô cực là `ArgumentError`.
- Test: 38 case, gồm so sánh `sweepBox` với bản vét cạn từng bước nhỏ trên 600 trường hợp ngẫu nhiên (kiểm trước điểm dừng không chồng, sau điểm dừng thì chồng), `pushOutOf` đối chiếu với cách tính độc lập bốn khoảng tách, vòng tròn với hộp đối chiếu với lấy mẫu điểm.
- Khi viết test tôi đã sai ba kỳ vọng và gặp một lỗi thật của code: một hộp rộng 0 vẫn bị `intersects` coi là giao nhau với hộp khác nếu nằm bên trong (đã sửa: yêu cầu cả hai hộp có diện tích). Hai kỳ vọng sai là về hình học góc của tôi (một đường x+y=30 thật sự xuyên qua hộp), nên sửa test, không sửa mã.
- Mutation: 48 đột biến, 2 sống sót ở lượt đầu: một kiểm tra hộp suy biến trong `_entryTime` là thừa (khi rộng 0, `enter < exit` đã sai), nên bỏ và ghi chú; một điều kiện chiều cao 0 chỉ lộ ra khi thêm test hộp cao 0 và nằm ngang. Chạy lại các đột biến liên quan: đều bị bắt.
- Giới hạn: chưa có đa giác, xoay hay hình chữ nhật xoay; theo phạm vi task.

