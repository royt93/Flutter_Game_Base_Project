---
id: FEAT-260
title: "Pathfinding có chi phí ô: đường ngắn nhất khi mỗi ô tốn chi phí khác nhau (bùn, nước, đường), mở rộng findPathAStar"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất của Claude 2026-12-14 (sau 0.14.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

`findPathBfs` và `findPathAStar` (FEAT-215) coi mọi bước là 1. KHÔNG có đường đi theo chi phí ô, nên game chiến thuật/idle có địa hình khác nhau phải tự viết Dijkstra.

## Rủi ro đã nêu

Dễ lệch với hành vi cũ (thứ tự hoà, quy tắc không cắt góc chéo) và dễ phình thành thư viện đồ thị. Phải giữ NGUYÊN hai hàm cũ và quy tắc 'bước chéo không cắt góc tường'; chỉ thêm hàm mới.

## Phạm vi đề xuất

- `findPathWeighted<T>(grid, start, goal, {required int? Function(T cell) costOf, neighbors = GridNeighbors.four})` -> `SdkResult<WeightedPath?>`; `costOf` trả chi phí đi VÀO ô (số nguyên >= 1) hoặc `null` nếu ô chặn; `WeightedPath{cells, totalCost}`.
- Dùng A* với heuristic chấp nhận được (khoảng cách nhỏ nhất nhân chi phí nhỏ nhất đã thấy, hoặc Dijkstra khi không chắc); kết quả tối ưu, thứ tự hoà tất định (cùng thứ tự láng giềng như `findPathBfs`).
- Chi phí 0, âm hoặc quá lớn gây tràn tổng là `SdkFailure` kiểu `validation` (không ném); điểm đầu/cuối ngoài lưới là `validation`; đầu/cuối bị chặn hoặc không có đường là `SdkSuccess(null)` như hàm cũ.
- Test: lưới chi phí đều cho cùng độ dài với `findPathBfs`; đường vòng khi có ô đắt; bước chéo không cắt góc; tổng chi phí khớp một Dijkstra vét cạn viết riêng trên nhiều lưới ngẫu nhiên có seed; chặn hoàn toàn; 1x1; tràn tổng.

## Câu hỏi mở

Chi phí tính khi đi VÀO ô hay khi rời. Đề xuất: đi vào (khớp trực giác 'bước lên bùn'), ô xuất phát không tính.

## Các bước (mỗi bước một commit, tick khi xong)

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter, trừ khi ghi khác). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, tương đương, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [ ] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [ ] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/weighted_pathfinding_test.dart`
