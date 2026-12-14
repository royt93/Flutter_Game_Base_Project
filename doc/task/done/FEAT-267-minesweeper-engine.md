---
id: FEAT-267
title: "Engine dò mìn thuần Dart dùng Grid, floodFill và SeededRandom"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `Grid<T>`, `GridPoint`, `floodFill`/`connectedRegions` và `SeededRandom`. Chưa có engine dò mìn nào; game phải tự viết phần đặt mìn an toàn lần đầu và mở rộng vùng trống.

## Rủi ro đã nêu

Dễ phình thành game đầy đủ (giao diện, bộ đếm giờ, bảng điểm). Chỉ làm luật: bàn, mìn, mở ô, cờ, trạng thái, lưu và khôi phục; không giao diện, không đồng hồ.

## Phạm vi đề xuất

- `MinesweeperEngine` nhận `width`, `height`, `mines`, `seed`; mìn đặt LAZY ở lần mở đầu tiên, tránh ô đó và 8 ô quanh nó khi còn đủ chỗ (nếu không đủ thì chỉ tránh chính ô đó, ghi rõ trong dartdoc).
- `reveal(point)`, `toggleFlag(point)`, `chord(point)` (mở các ô quanh một số đã đủ cờ), trạng thái `playing/won/lost`, đếm mìn còn lại; mở ô trống dùng `floodFill` hiện có.
- Giới hạn kích thước (ví dụ 2..50 mỗi chiều) và số mìn 1..ô-1; sai cấu hình trả `SdkFailure.validation`.
- `toJson` và `restore` không bao giờ ném, kiểm tra nhất quán (số mìn, số cờ, ô đã mở không phải mìn).
- Test: đối chiếu số mìn lân cận với cách đếm viết riêng trên nhiều bàn ngẫu nhiên có seed, lần mở đầu không bao giờ thua, thắng khi mở hết ô an toàn, mở rộng vùng trống đúng, cờ không cho mở, khôi phục từ lưu hỏng.

## Câu hỏi mở

Ô đầu tiên có cần an toàn cả 8 ô quanh để chắc chắn mở được vùng trống không? Đề xuất: có, nếu số mìn cho phép; nếu không thì chỉ ô đó.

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

- `flutter test test/core/utils/minesweeper_engine_test.dart`

## Kết quả thực hiện

- Câu hỏi mở đã chốt theo đề xuất: ô đầu và cả 8 ô quanh luôn an toàn nếu số mìn cho phép (`ô còn lại >= số mìn`, đúng biên được pin bằng cặp 4x4 với 7 và 8 mìn); nếu không đủ chỗ thì chỉ ô đầu an toàn.
- API: `MinesweeperEngine.create({width, height, mines, seed})` (2..50 mỗi cạnh, 1..số ô trừ 1 mìn) trả `SdkResult`; `reveal`, `toggleFlag`, `chord` trả `SdkResult`; `view`/`numberAt` ném `RangeError` ngoài bàn; `toJson`/`restore` (không bao giờ ném). Mìn đặt lười ở lần mở đầu bằng xáo trộn Fisher-Yates một phần với `SeededRandom`.
- Không dùng `floodFill` của kit: nó không bước chéo giữa hai ô bị chặn, trong khi dò mìn mở lan theo 8 hướng. Engine tự lan, đã đối chiếu với bản đệ quy viết riêng.
- Giá trị chuẩn: 5 bố cục mìn (9x9, 10x8, hai ca biên 4x4, 5x5 seed âm) tính độc lập bằng Python cài lại thuật toán `SeededRandom`, rồi cố định trong test.
- Lỗi tìm thấy nhờ test dựng sẵn: `chord` chạm hai mìn từng mở CẢ HAI ô, khiến bản lưu của ván thua bị chính `restore` từ chối. Nay chỉ mìn đầu tiên được mở, mìn sau giữ đóng và hiện thành `mine` khi thua.
- Mã dư bỏ sau lượt đột biến đầu: điều kiện `_isMine != null` trong thắng, nhánh "số 0 thì không chord", kiểm tra `closed.isEmpty` (chord trên ô 0 nay mở các ô lân cận còn đóng, an toàn vì không có mìn quanh).
- Test: 45 case (35 ban đầu + bố cục chuẩn, ô mìn không có số, 8 tình huống chord dựng bằng `restore`, khứ hồi ván thua do chord, 31 bản lưu hỏng).
- Kiểm tra mutant: lượt 1 có 88 mutant, 13 sống sót (7 do thiếu test, 3 là mã dư, còn lại do chord); lượt 2 có 19 mutant trên mã đã sửa, 18 bị bắt. Mutant sống sót duy nhất `_exploded = i` thành `_exploded ??= i` là tương đương, vì mìn thứ hai đã thoát sớm nên `_exploded` luôn null tại đó. Một mutant ở lượt 1 (kiểu `exploded`) trượt neo do formatter, đã được các mutant restore ở lượt 2 và test bản lưu hỏng bao phủ gián tiếp, chưa chạy lại riêng.
- Giới hạn: không có đồng hồ, không gợi ý, không đảm bảo bàn giải được không cần đoán; chưa có màn demo trong `example/`.
- Cổng cuối: analyze sạch; 5555 test gốc đạt; API check, dartdoc, 5 quality gate đạt. Chưa chạy example (không đụng example) và không chạy trên thiết bị thật.
