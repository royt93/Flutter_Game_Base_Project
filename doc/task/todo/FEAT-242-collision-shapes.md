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

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Đối chiếu kết quả `sweepAabb` với một bản vét cạn từng bước nhỏ trong test để bắt lỗi làm tròn.
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check, chạy từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn), baseline phải xanh trước; đột biến sống sót phải được giải thích (thiếu test hay mã thừa).
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai (`tool/dartdoc_coverage_check.dart`).
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Quy ước chạm mép được ghi và có test hai phía.
- [ ] `sweepAabb` không để vật tốc độ lớn xuyên qua tường mỏng (test với bản vét cạn).
- [ ] Giá trị NaN/vô cực bị từ chối bằng `ArgumentError`.
- [ ] Không có vận tốc, phản xạ hay vật lý trong API công khai.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/collision_shapes_test.dart`
