---
id: AUDIT-H01
title: "Xử lý tồn dư thông tin ký trong lịch sử git (chi tiết ở báo cáo audit riêng)"
type: bug
layer: audit-2026-12-24
priority: P0
effort: M
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

Audit 2026-12-24 phát hiện thông tin ký ứng dụng còn trong lịch sử git công khai. Chi tiết, hash commit và bằng chứng nằm ở báo cáo audit RIÊNG TƯ trong vault `myKeyStore/audits/`, cố ý không lặp lại ở đây. Chủ dự án đã chọn ghi nhận trước, chưa xử lý. Mức: HIGH (app chưa phát hành); nâng CRITICAL nếu từng phát hành.

## Phạm vi

kho lưu khoá riêng `myKeyStore/com.galaxyjoy.roycasualkit/`, `example/android/app.properties` (gitignore), tài liệu. Không đụng logic app.

## Các bước

1. Hỏi chủ dự án (AskUserQuestion) hướng xử lý: xoay khoá, đặt lại upload key nếu đã lên store, và có viết lại lịch sử hay không (nguy hiểm, cần xác nhận riêng).
2. Nếu xoay khoá: tạo keystore mới, lưu vault, cập nhật `app.properties`, KHÔNG xoá keystore cũ trong vault.
3. Cập nhật `example/android/app.properties.example` và README nếu đổi quy trình.
4. Chạy `cd example && flutter build apk --release` và kiểm chữ ký bằng `apksigner verify --print-certs`.

## Lệnh kiểm chứng nhanh

- ``git log --all --diff-filter=A --name-only --format= | rg -i '\.jks$'` (kỳ vọng rỗng chỉ nếu đã viết lại lịch sử); build release ký thành công bằng khoá mới.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Xử lý tồn dư thông tin ký trong lịch sử git (chi tiết ở báo cáo audit riêng)" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: Audit 2026-12-24 phát hiện thông tin ký ứng dụng còn trong lịch sử git công khai. Chi tiết, hash commit và bằng chứng nằm ở báo cáo audit RIÊNG TƯ trong vault `myKeyStore/audits/`, cố ý không lặp lại ở đây. Chủ dự án đã chọn ghi nhận trước, chưa xử lý. Mức: HIGH (app chưa phát hành); nâng CRITICAL nếu từng phát hành.
Phạm vi cho phép: kho lưu khoá riêng `myKeyStore/com.galaxyjoy.roycasualkit/`, `example/android/app.properties` (gitignore), tài liệu. Không đụng logic app.
Việc cần làm:
1. Hỏi chủ dự án (AskUserQuestion) hướng xử lý: xoay khoá, đặt lại upload key nếu đã lên store, và có viết lại lịch sử hay không (nguy hiểm, cần xác nhận riêng).
2. Nếu xoay khoá: tạo keystore mới, lưu vault, cập nhật `app.properties`, KHÔNG xoá keystore cũ trong vault.
3. Cập nhật `example/android/app.properties.example` và README nếu đổi quy trình.
4. Chạy `cd example && flutter build apk --release` và kiểm chữ ký bằng `apksigner verify --print-certs`.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `git log --all --diff-filter=A --name-only --format= | rg -i '\.jks$'` (kỳ vọng rỗng chỉ nếu đã viết lại lịch sử); build release ký thành công bằng khoá mới.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.
