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

- [ ] Chốt API, biên và câu hỏi mở; nếu còn nhiều hướng đáng kể, hỏi owner trước khi code.
- [ ] Viết test trước và xác nhận đỏ; tính giá trị kỳ vọng độc lập; triển khai tối thiểu.
- [ ] `ArgumentError` cho cấu hình sai từ caller; `SdkFailure.validation` cho dữ liệu runtime không tin cậy; `restore` không bao giờ ném.
- [ ] Mutation check: baseline xanh; timeout từng mutant và kill cả nhóm tiến trình; không chạy mutant gây vòng lặp vô hạn; stage nguồn trước; giải thích mọi survivor.
- [ ] Export, snapshot/check API, CHANGELOG (tiếng Anh) trong `## Unreleased`, dartdoc (tiếng Anh).
- [ ] Analyze, test gốc, 5 quality gate; ghi kết quả thật rồi chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Biên và hợp đồng lỗi trong Phạm vi đều có test; giá trị kỳ vọng đối chiếu độc lập.
- [ ] Dữ liệu không tin cậy không làm hỏng trạng thái hay treo; `restore` không bao giờ ném.
- [ ] Mọi API công khai có dartdoc (tiếng Anh) nêu giới hạn và điều không hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/minesweeper_engine_test.dart`
