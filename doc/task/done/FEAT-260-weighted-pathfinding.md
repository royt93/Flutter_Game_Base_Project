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

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter, trừ khi ghi khác). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, tương đương, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [x] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [x] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/weighted_pathfinding_test.dart`

## Kết quả thực hiện

- API (thêm vào `lib/core/utils/grid_pathfinding.dart`, KHÔNG sửa `findPathBfs`/`findPathAStar`): `findPathWeighted<T>(grid, start, goal, {required int? Function(T) costOf, neighbors})` -> `SdkResult<WeightedPath?>`, `WeightedPath{cells, totalCost}`, hằng `maxStepCost = 1000000`.
- Dùng "Đề xuất": chi phí tính khi đi VÀO ô, ô xuất phát không tính (đường một ô tốn 0). `costOf` trả số nguyên 1..`maxStepCost` hoặc `null` (tường), được hỏi đúng một lần cho mỗi ô. Bước chéo tốn đúng chi phí ô nó vào (nên chéo rẻ hơn hai bước thẳng). Cùng quy tắc "không cắt góc tường" và cùng thứ tự láng giềng như `findPathBfs`.
- Giới hạn: chi phí ngoài 1..1.000.000 ở BẤT KỲ ô nào (kể cả xa đường đi) là `validation`, ưu tiên báo trước cả ô xuất phát bị chặn; với tối đa 4 triệu ô và tối đa 1 triệu mỗi ô thì tổng không thể tràn. Điểm đầu/cuối ngoài lưới là `validation`; đầu/cuối bị chặn hoặc không có đường là `SdkSuccess(null)` như hàm cũ.
- Thuật toán: A* với đoán 'số bước tối thiểu còn lại x chi phí rẻ nhất' (không bao giờ đoán quá, nhất quán), hàng đợi dùng lại `_MinHeap` có thứ tự hoà ổn định, nên cùng lưới ra cùng đường.
- Test: 21 case. Đối chiếu với một Dijkstra riêng (quét tìm ô rẻ nhất, không hàng đợi, không đoán) trên 400 bàn ngẫu nhiên x 2 chế độ: cùng chi phí tối ưu, đường đi liền kề, không đi vào tường, không cắt góc, tổng chi phí khớp từng ô, không lặp ô; khi mọi ô cùng chi phí thì ra ĐÚNG đường của `findPathAStar` (200 bàn x 2 chế độ); các ví dụ tính tay (đường vòng qua bùn, bùn đủ rẻ thì đi thẳng, chéo vs hai bước thẳng, góc tường, 1x1, hành lang); giới hạn đúng 1.000.000 viết bằng số cụ thể; `costOf` gọi đúng 42 lần cho lưới 7x6; lỗi nêu đúng ô sai đầu tiên theo thứ tự đọc; bàn 250x250 chéo dưới 5 giây.
- Mutation: 43 đột biến (33 + 8 chạy lại do neo trùng với `findPathAStar` + 2 sau khi đổi mã). Sống sót lần đầu: giới hạn `maxStepCost` (test dùng chính hằng số nên đổi hằng không lộ; đã thêm test dùng số 1.000.000 cụ thể) và 'ô lỗi đầu tiên' (thêm test thông báo); các đột biến còn lại sống sót là TƯƠNG ĐƯƠNG: ba bước `done` (bỏ qua ô đã chốt khi lấy ra, đánh dấu đã chốt, bỏ qua ô láng giềng đã chốt) chỉ tránh làm lại việc vì đoán nhất quán, đã XOÁ cả ba (đơn giản hơn, kết quả giữ nguyên, các test vẫn xanh); và kiểm tra 'đích bị chặn' sớm: giữ lại vì tránh quét cả bàn khi đích không vào được, kết quả không đổi nên không test được.
- Chưa làm: chi phí theo hướng đi hoặc theo ô rời đi; chi phí âm hoặc 0 (cố ý bị từ chối); đường đi nhiều đích.
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5410 test gốc xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Không đổi `example/`.
