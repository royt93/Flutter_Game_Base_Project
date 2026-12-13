---
id: FEAT-253
title: "SpatialHash: lưới băm để tìm cặp vật thể gần nhau mà không so sánh mọi cặp (ghép với CollisionBox)"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất của Claude 2026-12-13 (sau 0.12.0 và đợt FEAT-240..247), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `CollisionBox`/`CollisionCircle` (FEAT-242). Flame có broad-phase riêng cho game Flame. KHÔNG có cấu trúc tìm 'những vật nào gần vùng này' thuần Dart.

## Rủi ro đã nêu

Chỉ đáng khi có RẤT NHIỀU vật thể (hàng trăm); với vài chục thì so sánh mọi cặp nhanh hơn. Bước 1 phải đo (một benchmark nhỏ) để nêu ngưỡng thật và dừng báo owner nếu không có lợi.

## Phạm vi đề xuất

- `SpatialHash<T>({required double cellSize})`: `insert(id, CollisionBox)`, `update(id, box)`, `remove(id)`, `query(CollisionBox) -> Iterable<id>` (không sót, có thể thừa, người gọi kiểm lại bằng `intersects`), `pairs()` các cặp ứng viên không lặp; trả ứng viên theo thứ tự xác định.
- Test: không bao giờ sót cặp thật so với bản vét cạn (nhiều bố cục ngẫu nhiên có seed), vật thể nằm vắt qua nhiều ô, di chuyển qua ranh giới ô, xoá rồi chèn lại, kích thước ô rất nhỏ/rất lớn, toạ độ âm.
- Benchmark nhỏ ghi ngưỡng số vật thể từ đó nó nhanh hơn vét cạn.

## Câu hỏi mở

Có cần hỗ trợ vòng tròn. Đề xuất: chỉ hộp bao (`CollisionBox`); vòng tròn dùng hộp bao của nó.

## Các bước (mỗi bước một commit, tick khi xong)

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Bước 1 gồm benchmark để quyết định có làm hay không.
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Không sót cặp thật so với bản vét cạn trên nhiều bố cục ngẫu nhiên.
- [ ] Có số đo thật về ngưỡng lợi; nếu không có lợi thì đóng task với kết luận 'không làm'.
- [ ] Thứ tự kết quả xác định.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/spatial_hash_test.dart`
