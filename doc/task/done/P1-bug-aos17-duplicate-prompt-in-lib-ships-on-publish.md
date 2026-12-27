---
id: AOS17-01
title: "Tệp `lib/aos17.MD.MD` (bản trùng prompt nội bộ) sẽ lọt vào gói pub.dev ở lần publish tới"
type: bug
layer: aos17-2026-12-27
priority: P1
effort: S
source: "doc/audit/aos17.MD, giai đoạn 0 và 1, bằng chứng ở audit_report/roy_casual_kit_20261224/evidence/aos17/"
---

## Bối cảnh

`lib/aos17.MD.MD` (commit `c9bfbd91`) giống hệt `doc/audit/aos17.MD`, nằm trong `lib/` và `.pubignore` không chặn nó. `dart pub publish --dry-run` trên `git archive HEAD` liệt kê nó. Đã kiểm các gói đã phát hành 0.27.0, 0.26.0, 0.20.0 tải từ pub.dev: không có file này, nên chỉ lần publish tới bị ảnh hưởng.

## Phạm vi

`.pubignore`, `lib/aos17.MD.MD`.

## Các bước

1. Chủ dự án chọn hướng qua AskUserQuestion: (a) thêm vào `.pubignore` và xoá bản trùng trong `lib/`, (b) chỉ thêm vào `.pubignore`. Đến nay chưa chọn nên KHÔNG tự xoá file nào.
2. Viết kiểm tra (test/tool) chạy `git archive HEAD` rồi khẳng định không file `.MD` nào ngoài README/CHANGELOG/CLAUDE nằm trong `lib/` của gói.
3. Áp dụng hướng đã chọn.
4. Chạy `dart pub publish --dry-run` từ `git archive` và đối chiếu danh sách file.

## Lệnh kiểm chứng nhanh

- `dart pub publish --dry-run` trên archive HEAD không liệt kê `aos17`; test mới xanh.

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Tệp `lib/aos17.MD.MD` (bản trùng prompt nội bộ) sẽ lọt vào gói pub.dev ở lần publish tới" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: `lib/aos17.MD.MD` (commit `c9bfbd91`) giống hệt `doc/audit/aos17.MD`, nằm trong `lib/` và `.pubignore` không chặn nó. `dart pub publish --dry-run` trên `git archive HEAD` liệt kê nó. Đã kiểm các gói đã phát hành 0.27.0, 0.26.0, 0.20.0 tải từ pub.dev: không có file này, nên chỉ lần publish tới bị ảnh hưởng.
Phạm vi cho phép: `.pubignore`, `lib/aos17.MD.MD`.
Việc cần làm:
1. Chủ dự án chọn hướng qua AskUserQuestion: (a) thêm vào `.pubignore` và xoá bản trùng trong `lib/`, (b) chỉ thêm vào `.pubignore`. Đến nay chưa chọn nên KHÔNG tự xoá file nào.
2. Viết kiểm tra (test/tool) chạy `git archive HEAD` rồi khẳng định không file `.MD` nào ngoài README/CHANGELOG/CLAUDE nằm trong `lib/` của gói.
3. Áp dụng hướng đã chọn.
4. Chạy `dart pub publish --dry-run` từ `git archive` và đối chiếu danh sách file.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `dart pub publish --dry-run` trên archive HEAD không liệt kê `aos17`; test mới xanh.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- Khi bắt tay làm (2026-12-27), `lib/aos17.MD.MD` đã không còn trong cây git: commit `60188c10` của chủ dự án đã xoá nó, nên không có file nào để tôi xoá. Các gói đã phát hành 0.27.0, 0.26.0 và 0.20.0 không chứa `aos17` (đã tải từ pub.dev để kiểm).
- Không cần thêm luật `.pubignore`: dòng `doc/` (`.pubignore:56`) đã loại cả `doc/audit/aos17.MD` và `audit.MD`; `dart pub publish --dry-run` trên `git archive HEAD` không liệt kê chúng.
- Đã thêm `test/tool/lib_ships_only_source_test.dart` (2 test): `lib/` không chứa tệp `.md`/`.txt`, và `.pubignore` còn luật `doc/` trong khi `doc/audit/aos17.MD` vẫn tồn tại. Đã chứng minh bắt được cả hai lỗi: đặt thử `lib/NOTES.md` thì đỏ, bỏ luật `doc/` thì đỏ (đã hoàn lại cả hai).
- Giới hạn trung thực: test đỏ lúc đầu chỉ ở nhánh `.pubignore` vì lúc đó file lạ đã bị xoá. Rủi ro đã được chủ dự án gỡ bằng commit riêng, test này chỉ giữ cho nó không tái diễn.

