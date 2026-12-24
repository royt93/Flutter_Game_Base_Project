---
id: AUDIT-N01
title: "Demo cho Nối chữ, KenKen và Nonogram dùng bộ sinh đề"
type: new
layer: audit-2026-12-24
priority: P2
effort: L
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

Ba engine đã phát hành ở 0.20.0 (`WordChainEngine`, `KenKenGenerator`, `NonogramGenerator`) chưa có màn demo; Nonogram demo hiện dùng ba tranh cố định. Bản KenKen dở dang nằm ngoài repo (chưa commit).

## Phạm vi

`example/lib/screens/`, `example/test/`, `lib/core/app_translations.dart` (khoá mới đủ 7 ngôn ngữ), `mini_game_hub_screen.dart`.

## Các bước

1. Mỗi màn bản tối thiểu, lưu và khôi phục, nhãn đọc màn hình, bố cục đủ cỡ màn (gồm 200 dp, RTL, chữ 2x).
2. Nối chữ cần từ điển mẫu nhỏ kèm theo; hỏi chủ dự án nguồn từ điển.
3. Dùng `Visibility(maintainSize)` giữ chỗ thông điệp để bàn không nhảy.
4. Kiểm đột biến thủ công cho các nhánh logic của màn.

## Lệnh kiểm chứng nhanh

- ``cd example && flutter analyze && flutter test`; `flutter test test/core/app_translations_test.dart`.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Demo cho Nối chữ, KenKen và Nonogram dùng bộ sinh đề" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: Ba engine đã phát hành ở 0.20.0 (`WordChainEngine`, `KenKenGenerator`, `NonogramGenerator`) chưa có màn demo; Nonogram demo hiện dùng ba tranh cố định. Bản KenKen dở dang nằm ngoài repo (chưa commit).
Phạm vi cho phép: `example/lib/screens/`, `example/test/`, `lib/core/app_translations.dart` (khoá mới đủ 7 ngôn ngữ), `mini_game_hub_screen.dart`.
Việc cần làm:
1. Mỗi màn bản tối thiểu, lưu và khôi phục, nhãn đọc màn hình, bố cục đủ cỡ màn (gồm 200 dp, RTL, chữ 2x).
2. Nối chữ cần từ điển mẫu nhỏ kèm theo; hỏi chủ dự án nguồn từ điển.
3. Dùng `Visibility(maintainSize)` giữ chỗ thông điệp để bàn không nhảy.
4. Kiểm đột biến thủ công cho các nhánh logic của màn.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `cd example && flutter analyze && flutter test`; `flutter test test/core/app_translations_test.dart`.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.
