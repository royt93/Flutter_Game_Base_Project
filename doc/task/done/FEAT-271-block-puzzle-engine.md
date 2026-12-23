---
id: FEAT-271
title: "Engine xếp khối kiểu block puzzle: đặt khối trên bảng, xoá hàng/cột đầy, combo, hết nước đi"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<T>`, `ShuffleBag`, `ComboTracker`, `SeededRandom`, `UndoStack`. Chưa có luật trò xếp khối đặt tay (bảng 8x8, ba khối cho trước, xoá hàng/cột đầy).

## Rủi ro đã nêu

Bộ khối và công thức điểm là quyết định thiết kế của từng game; engine không được tự áp một bộ duy nhất. Không xoay khối, không hoạt ảnh, không giao diện, không đồng hồ.

## Phạm vi đề xuất

- `BlockPuzzleEngine.create({width, height, pieces, seed})` với `pieces` do caller đưa (mỗi khối là danh sách ô tương đối), bảng 4..16 mỗi cạnh.
- Mỗi lượt phát ba khối từ túi có seed; `place(pieceIndex, origin)` trả `SdkResult` với danh sách ô đã xoá, số hàng/cột xoá cùng lúc.
- Hết nước đi khi không khối nào còn chỗ đặt; thua phải chính xác, không dựa vào ước lượng.
- Điểm và combo trả dạng số liệu thô (ô đặt, dòng xoá, chuỗi liên tiếp) để game tự quy ra điểm.
- `toJson`/`restore` không ném, kiểm tra ô trống/đầy hợp lệ, khối chờ hợp lệ.
- Test: đối chiếu mô hình viết riêng trên nhiều ván có seed, xoá đồng thời hàng và cột, bảng đầy, bất khả thi, khôi phục từ lưu hỏng.

## Câu hỏi mở

Điểm số tính trong engine hay để game quyết? Đề xuất: engine chỉ báo số liệu thô.

## Các bước

- [x] Chốt API, biên và câu hỏi mở; nếu còn nhiều hướng đáng kể, hỏi owner trước khi code.
- [x] Viết test trước và xác nhận đỏ; tính giá trị kỳ vọng độc lập; triển khai tối thiểu.
- [x] `ArgumentError` cho cấu hình sai từ caller; `SdkFailure.validation` cho dữ liệu runtime không tin cậy; `restore` không bao giờ ném.
- [x] Mutation check: baseline xanh; timeout từng mutant và kill cả nhóm tiến trình; không chạy mutant gây vòng lặp vô hạn; stage nguồn trước; giải thích mọi survivor.
- [x] Export, snapshot/check API, CHANGELOG (tiếng Anh) trong `## Unreleased`, dartdoc (tiếng Anh).
- [x] Analyze, test gốc, 5 quality gate; ghi kết quả thật rồi chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Biên và hợp đồng lỗi trong Phạm vi đều có test; giá trị kỳ vọng đối chiếu độc lập.
- [x] Dữ liệu không tin cậy không làm hỏng trạng thái hay treo; `restore` không bao giờ ném.
- [x] Mọi API công khai có dartdoc (tiếng Anh) nêu giới hạn và điều không hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/block_puzzle_engine_test.dart`

## Kết quả thực hiện

- Câu hỏi mở chốt theo đề xuất: engine chỉ báo số liệu thô (`BlockPlacement`: ô đặt, hàng/cột/ô bị xoá, chuỗi liên tiếp), điểm do game quy đổi.
- API: `BlockPuzzleEngine.create({width, height, pieces, seed})` (cạnh 4..16, 1..32 khối, mỗi khối nằm trong 5x5 và chạm cột trái và hàng trên), `place(slot, origin)`, `canPlace`, `handPiece`, `isFilled`, `piece`, `status`, `toJson`/`restore`. Mỗi lượt phát tay ba khối chọn độc lập (có thể lặp) từ `SeededRandom`, KHÔNG dùng `ShuffleBag` như đề xuất ban đầu vì túi xáo không cho phép lặp và đổi phân phối của game; đã ghi vào dartdoc và CHANGELOG. Cũng không dùng `ComboTracker` (nó dựa vào thời gian); chuỗi là số lần đặt liên tiếp có xoá dòng.
- Thua chính xác: kiểm tra mọi khối còn trong tay ở mọi vị trí, không ước lượng; sau khi thua mọi nước đi là `conflict`, nước sai trước đó là `validation`.
- `restore` không bao giờ ném và lưu cả trạng thái bộ sinh (`rngState`), nên ván khôi phục phát đúng các tay sau; từ chối hàng/cột đầy còn đứng, tay không còn khối nào, `rngState` ngoài 32 bit, chuỗi lớn hơn số lần đặt.
- Giá trị chuẩn: các tay khối của hai seed (1 và -7, 5 hình) tính độc lập bằng Python cài lại `SeededRandom`, cố định trong test.
- Test: 26 case: biên mọi tham số tạo ván, mô hình riêng chạy 40 ván ngẫu nhiên (đối chiếu bảng, hàng/cột bị xoá, trạng thái), xoá cùng lúc hàng và cột, hai hàng, ô giao nhau tính một lần, nước đi sai không đổi trạng thái, bàn thua dựng sẵn, 30 bản lưu hỏng.
- Kiểm tra mutant: 61 mutant lượt đầu, 6 sống sót. Ba là mã dư nên xoá (giới hạn 25 ô của khối và kiểm tra khối rỗng đều đã được bảo đảm bởi giới hạn 5x5 cộng điều kiện chạm cột trái/hàng trên; kiểm tra `placements < 0` thừa vì `streak <= placements` cùng `streak >= 0` đã chặn). Hai thiếu test (toạ độ y âm của khối, khối chỉ đặt được ở cột cuối) nên bổ sung. Một tương đương (đổi thứ tự thông báo lỗi). Chạy lại 16 mutant liên quan: 16/16 bị bắt.
- Giới hạn: không xoay khối, không điểm số, không đồng hồ; không đảm bảo mọi tay đều sống sót được. Chưa có màn demo trong example, chưa chạy trên thiết bị thật.
- Cổng cuối: analyze sạch; 5640 test gốc, API check, dartdoc, 5 quality gate đạt.

