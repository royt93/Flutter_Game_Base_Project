---
id: AUDIT-U01
title: "USP: bộ đề puzzle xác minh duy nhất nghiệm, tất định theo seed, không cần máy chủ"
type: usp
layer: audit-2026-12-24
priority: P3
effort: L
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

Kit đã có sinh và giải Sudoku, KenKen, Nonogram, dò mìn, tìm chữ cùng đối chiếu độc lập; đây là điểm khác biệt so với các bộ khởi động casual thông thường (đề lặp lại được theo seed, chứng minh duy nhất nghiệm, lưu và khôi phục an toàn).

## Phạm vi

tài liệu `README`, một màn hub "Puzzle pack" trong `example/`, có thể thêm hàm tiện ích chung (hỏi trước khi đụng API đã phát hành).

## Các bước

1. Viết tài liệu nêu rõ bảo đảm (duy nhất nghiệm, giới hạn ngân sách, tất định) và những điều KHÔNG bảo đảm.
2. Màn hub liệt kê các puzzle theo ngày (`dailySeed`), mỗi ngày một đề giống nhau trên mọi máy.
3. Hỏi chủ dự án có muốn đưa lên mô tả gói pub.dev không.

## Lệnh kiểm chứng nhanh

- ``dart pub publish --dry-run` 0 cảnh báo; màn hub có widget test; số liệu quảng bá khớp với test.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "USP: bộ đề puzzle xác minh duy nhất nghiệm, tất định theo seed, không cần máy chủ" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: Kit đã có sinh và giải Sudoku, KenKen, Nonogram, dò mìn, tìm chữ cùng đối chiếu độc lập; đây là điểm khác biệt so với các bộ khởi động casual thông thường (đề lặp lại được theo seed, chứng minh duy nhất nghiệm, lưu và khôi phục an toàn).
Phạm vi cho phép: tài liệu `README`, một màn hub "Puzzle pack" trong `example/`, có thể thêm hàm tiện ích chung (hỏi trước khi đụng API đã phát hành).
Việc cần làm:
1. Viết tài liệu nêu rõ bảo đảm (duy nhất nghiệm, giới hạn ngân sách, tất định) và những điều KHÔNG bảo đảm.
2. Màn hub liệt kê các puzzle theo ngày (`dailySeed`), mỗi ngày một đề giống nhau trên mọi máy.
3. Hỏi chủ dự án có muốn đưa lên mô tả gói pub.dev không.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `dart pub publish --dry-run` 0 cảnh báo; màn hub có widget test; số liệu quảng bá khớp với test.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- Chủ dự án chọn cả ba phần: tài liệu bảo đảm, màn hub theo ngày, đưa vào mô tả pub.dev.
- **README**: mục "Puzzle pack" nêu rõ điều được bảo đảm (đúng một đáp án; cùng seed cùng đề; không cần máy chủ; lỗi trả `SdkResult`) và điều KHÔNG bảo đảm (độ khó, luôn sinh được, tranh có nghĩa, cùng đề giữa các phiên bản kit vì test chỉ đóng băng `SeededRandom` và `dailySeed`, không đóng băng đề do bộ sinh tạo ra). Mỗi dòng đều đối chiếu được với tài liệu dartdoc/test của bộ sinh.
- **Màn "Daily puzzles"** (`example/lib/screens/daily_puzzles_screen.dart`, nút `hubDaily`, 7 ngôn ngữ `daily_*`): hàm `dailyPuzzles(epochDay)` tạo Sudoku, KenKen 4x4, Nonogram 5x5 từ `dailySeed(gameKey: 'daily_<game>')`, in seed, số liệu, "dấu vân tay" 8 hex để so sánh giữa hai máy, và chạy lại bộ giải ngay lúc đó để ghi "đúng một đáp án". Có nút ngày trước/sau.
- **Kiểm tra độc lập**: `example/test/daily_puzzles_screen_test.dart` (13 test) đếm số đáp án bằng bộ giải VIẾT RIÊNG trong test (quay lui Sudoku, vét cạn 576 ô vuông Latin cho KenKen, vét cạn từng hàng cho Nonogram) trên 3 ngày liên tiếp: cả ba đều đúng 1 đáp án. Cùng ngày cùng đề, khác ngày khác đề, ngày âm và ngày rất lớn không ném lỗi, dấu vân tay luôn 8 hex (60 ngày).
- Đột biến 19 điểm; 6 sống sót đều là tương đương hoặc không với tới nếu bộ sinh đúng (kiểm `solutions.length == 1` so với `>= 1` khi chỉ xin 2 nghiệm và đề luôn duy nhất, `complete`, giới hạn 50 lần thử seed, nhánh "không có đề").
- `pubspec.yaml` `description` đổi (162 ký tự) nhưng chỉ có hiệu lực khi phát hành bản kế tiếp; `dart pub publish --dry-run` chỉ cảnh báo vì cây git chưa commit, sẽ kiểm lại sau khi commit.
- Chưa làm: số liệu quảng bá trên pub.dev ngoài mô tả ngắn; chưa smoke test trên máy thật.
