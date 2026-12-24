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

- [x] Chốt API/giới hạn và mọi lựa chọn còn mở qua AskUserQuestion.
- [x] Test đỏ trước mã; mô hình đường đi độc lập, từ điển sai, ô lặp, bước chéo, từ trùng và lưu hỏng.
- [x] Đột biến có timeout, kill cả nhóm tiến trình; giải thích từng survivor.
- [x] Export, snapshot API, CHANGELOG và dartdoc tiếng Anh.
- [x] Analyze, test gốc và các cổng chất lượng; ghi kết quả thật khi đóng task.

## Kết quả thực hiện

- Hai lựa chọn thiết kế chốt qua AskUserQuestion: mỗi ô là một chuỗi do caller đưa (1..4 code point, nên `QU` dùng được), và `submit` trả một giá trị phân loại để game tự quy điểm và thông báo.
- API: `WordChainEngine.create({board, dictionary, minLength = 3, directions = 8})` (bảng mỗi cạnh 2..12, từ điển 1..200000 từ không rỗng, `minLength` 2..20, hướng 4 hoặc 8), `select(point)`, `clear()`, `submit()`, `path`, `word`, `foundWords`, `cellAt`, `toJson`/`restore`; enum `WordSubmitResult` (`accepted`, `tooShort`, `notInDictionary`, `alreadyFound`). Bảng và từ điển được sao chép.
- Quy tắc chọn: ô kề (4 hoặc 8 hướng), không dùng lại ô, chạm lại ô cuối thì lùi một bước, ô giữa chuỗi hoặc ô xa thì bị bỏ qua và không đổi gì (`false`); ô ngoài bảng là validation. Chuỗi bị từ chối giữ nguyên để người chơi sửa; chỉ `accepted` mới thêm từ và xoá chuỗi.
- Khớp chữ đúng như được đưa (không đổi hoa thường, không bỏ dấu); độ dài tối thiểu tính theo số Ô, không theo chữ cái (ghi trong dartdoc).
- `restore` không bao giờ ném và kiểm: cùng bảng và cài đặt, chuỗi gồm các ô khác nhau trong bảng và kề nhau theo hướng của ván này, mỗi từ đã tìm khác nhau và thuộc từ điển. KHÔNG dựng lại từ đã tìm trên bảng (duyệt như vậy tốn thời gian theo hàm mũ với bảng toàn một chữ), nên một bản lưu bị sửa tay vẫn có thể ghi một từ không dựng được; đã nêu trong dartdoc và CHANGELOG.
- Test: 23 case, gồm mô hình thường chạy 60 bảng ngẫu nhiên (cả ô `QU`, cả 4 và 8 hướng) so từng bước đường đi, chữ ghép, từ đã tìm và kết quả `submit`; bản lưu hỏng; ô cụm; chữ có dấu.
- Kiểm tra mutant: 53 mutant, 4 sống sót lượt đầu. Một tương đương (so ô kề bằng `<= 1` thay `== 1`: ô trùng nhau đã bị loại trước đó), một chỉ là kiểm tra kiểu giữ cho rõ, một là mã dư (xoá giới hạn độ dài danh sách từ đã tìm), một thiếu test (chỉ số ô ngoài bảng ở vị trí đầu của chuỗi), đã bổ sung và chạy lại. Một neo trượt do format đã sửa và bắt được.
- Giới hạn: không tìm từ trên bảng, không điểm số, không đồng hồ, chưa có màn demo.
- Cổng cuối: analyze sạch, 5724 test gốc, API check, dartdoc, 5 quality gate đạt.

