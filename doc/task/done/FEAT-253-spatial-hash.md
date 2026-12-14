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

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Bước 1 gồm benchmark để quyết định có làm hay không.
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Không sót cặp thật so với bản vét cạn trên nhiều bố cục ngẫu nhiên.
- [x] Có số đo thật về ngưỡng lợi; nếu không có lợi thì đóng task với kết luận 'không làm'.
- [x] Thứ tự kết quả xác định.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/spatial_hash_test.dart`

## Kết quả thực hiện

- Đo TRƯỚC khi làm (prototype tạm, không nằm trong repo; Dart VM trên Mac phát triển, hộp ~10 đơn vị, mật độ không đổi, dựng lại hash từ đầu mỗi lần): so từng cặp / hash: 10 vật 1 / 6 us; 50 vật 2 / 9 us; 100 vật 8 / 16 us; 200 vật 41 / 36 us; 500 vật 294 / 103 us; 1000 vật 1,4 ms / 0,2 ms; 5000 vật 44 ms / 1,2 ms. Ngưỡng hoà vốn ~200 vật; dưới đó so từng cặp nhanh hơn. Số liệu đã ghi vào dartdoc. Điện thoại chậm hơn về giá trị tuyệt đối (chưa đo trên máy thật).
- Quyết định của owner (AskUserQuestion 2026-12-14): LÀM và ghi rõ ngưỡng.
- API (`lib/core/utils/spatial_hash.dart`): `SpatialHash<K extends Object>({required cellSize})` với `put` (thêm hoặc di chuyển), `remove`, `clear`, `contains`, `length`, `query(area)` -> `SdkResult<List<K>>`, `pairs()` -> `List<(K, K)>`, `maxCellsPerBox = 10000`. Khác bản nháp: một hàm `put` thay cho `insert`+`update`; thứ tự kết quả là thứ tự id được thêm LẦN ĐẦU (di chuyển giữ chỗ), cặp sắp theo id thứ nhất rồi id thứ hai.
- Hợp đồng: danh sách rút gọn, KHÔNG sót cặp thật, có thể thừa cặp chỉ chung ô; người gọi xác nhận bằng `CollisionBox.intersects`. Mỗi cặp chỉ liệt kê ở ô chung đầu tiên nên không lặp. Hộp hoặc vùng truy vấn chạm quá 10000 ô, hoặc toạ độ ô vượt ~+/-2^30, là `SdkFailure` kiểu `validation` và không đổi gì (id đang có giữ hộp cũ); `cellSize` không dương hữu hạn là `ArgumentError`.
- Giới hạn đã biết: khoá ô là số nguyên 62 bit nên không dành cho web; xoá một id gỡ khỏi từng ô bằng `List.remove` (O(số vật trong ô)).
- Test: 21 case, gồm so với vét cạn trên 150 bố cục ngẫu nhiên (cỡ ô từ 0,5 đến 1000, toạ độ âm, hộp không diện tích): không sót cặp thật, không bịa cặp (mỗi cặp phải có ô chung tính độc lập), không lặp, đúng thứ tự; chuỗi put/di chuyển/xoá ngẫu nhiên đối chiếu mô hình; biên +/-2^30 và 10000 ô; kết quả giống nhau giữa các lần chạy.
- Mutation: 19 đột biến chạy. 3 sống sót ban đầu: `clear` không xoá ô (thiếu test, đã thêm test "không còn bóng ma" và đã bắt được), xoá ô trống khỏi bảng (chỉ ảnh hưởng bộ nhớ, không đổi kết quả công khai nên không test được; giữ lại để đạn di chuyển không làm bảng phình mãi), và một đột biến dựng sai, tương đương với bản gốc (bỏ qua). Hai đột biến lần đầu trượt vì neo trùng, đã chạy lại bằng neo cụ thể và bị bắt.
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5155 test gốc xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Không đổi `example/`.
