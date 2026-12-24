---
id: FEAT-275
title: "Engine nối chữ liền kề với từ điển do caller cung cấp"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Owner chọn ý tưởng 2026-12-23"
---

## Hiện trạng đã kiểm

Có `Grid`, `SeededRandom` và `WordSearchGenerator`; chưa có engine chọn chuỗi ô liền kề để ghép từ.

## Phạm vi đề xuất

- Bảng ký tự và từ điển do caller cung cấp, không kèm từ điển hay tự chuẩn hoá chữ.
- Chọn ô liền kề theo 4 hoặc 8 hướng, không lặp ô trong một chuỗi; bỏ chọn ô cuối để lùi một bước.
- Gửi từ: báo không thuộc từ điển, quá ngắn hoặc đã tìm thấy; không tự quy đổi điểm.
- Seed chỉ phục vụ tạo bảng nếu có; engine nhận bảng tạo sẵn để dễ kiểm thử.
- `toJson`/`restore` kiểm tra đường đi, từ đã tìm và cấu hình, không đổi trạng thái khi lưu sai.
- Chốt độ dài tối thiểu, cách biểu diễn Unicode và quyền sửa bảng trước khi triển khai.

## Rủi ro

Tiếng Việt dạng dựng sẵn/tổ hợp và ký tự nhiều code point không đồng nhất; phải công bố đơn vị ký tự và không tự đổi chữ hoa/thường. Không dùng kiểm tra chống giả mạo hay mã hoá.

## Nghiệm thu

- [ ] Chốt API/giới hạn và mọi lựa chọn còn mở qua AskUserQuestion.
- [ ] Test đỏ trước mã; mô hình đường đi độc lập, từ điển sai, ô lặp, bước chéo, từ trùng và lưu hỏng.
- [ ] Đột biến có timeout, kill cả nhóm tiến trình; giải thích từng survivor.
- [ ] Export, snapshot API, CHANGELOG và dartdoc tiếng Anh.
- [ ] Analyze, test gốc và các cổng chất lượng; ghi kết quả thật khi đóng task.
