---
id: AUDIT-L07
title: "Nhờ người bản ngữ duyệt bản dịch viết bằng máy (es, pt, id, th, ja)"
type: enhance
layer: audit-2026-12-24
priority: P2
effort: M
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

`lib/core/app_translations.dart`: test chỉ bảo đảm đủ khoá và placeholder, không bảo đảm đúng nghĩa; th và ja cần kiểm glyph trên máy (Baloo2 không có hai chữ viết này). Có khoá mới tuần này: `block_*`, `sudoku_*`, `nono_*`, `mine_*`.

## Phạm vi

`lib/core/app_translations.dart`, ảnh chụp màn hình; không đổi logic.

## Các bước

1. Xuất danh sách khoá theo ngôn ngữ cho người duyệt.
2. Áp dụng sửa, giữ nguyên placeholder `@n`, `@count`.
3. Chụp từng màn trên máy cho th và ja, kiểm glyph.
4. Cập nhật ghi chú trong `CLAUDE.md` về trạng thái duyệt.

## Lệnh kiểm chứng nhanh

- ``flutter test test/core/app_translations_test.dart` xanh; bộ ảnh màn hình th/ja đính kèm vault.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Nhờ người bản ngữ duyệt bản dịch viết bằng máy (es, pt, id, th, ja)" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: `lib/core/app_translations.dart`: test chỉ bảo đảm đủ khoá và placeholder, không bảo đảm đúng nghĩa; th và ja cần kiểm glyph trên máy (Baloo2 không có hai chữ viết này). Có khoá mới tuần này: `block_*`, `sudoku_*`, `nono_*`, `mine_*`.
Phạm vi cho phép: `lib/core/app_translations.dart`, ảnh chụp màn hình; không đổi logic.
Việc cần làm:
1. Xuất danh sách khoá theo ngôn ngữ cho người duyệt.
2. Áp dụng sửa, giữ nguyên placeholder `@n`, `@count`.
3. Chụp từng màn trên máy cho th và ja, kiểm glyph.
4. Cập nhật ghi chú trong `CLAUDE.md` về trạng thái duyệt.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `flutter test test/core/app_translations_test.dart` xanh; bộ ảnh màn hình th/ja đính kèm vault.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Tiến độ (2026-12-26, chưa đóng)
- Đã làm: `tool/translation_review.dart` (xuất/nhập CSV, chạy bằng `flutter test`, kiểm placeholder, chặn dữ liệu cũ, ghi nguyên tử), 7 test, hướng dẫn `docs/qa/translation_review.md`, 5 bảng CSV chờ duyệt ở `doc/task/evidence/LOW-07-translation-review/`.
- Chưa làm (cần người thật): người bản ngữ điền cột `reviewed`; chụp màn hình th/ja trên máy; cập nhật ghi chú trạng thái duyệt trong `CLAUDE.md`. Không có bản dịch nào được coi là đã duyệt.
- Giới hạn công cụ: chỉ sửa được bản đồ ngôn ngữ phẳng với thụt lề cố định hiện tại (nêu trong hướng dẫn).
- Cập nhật 2026-12-26 (sau 0.26.0): 5 bảng CSV xuất lại từ bản dịch hiện tại, mỗi bảng 380 dòng (bản cũ 330 dòng, thiếu 50 chuỗi của Hitori, Akari, Slitherlink, Masyu, Nurikabe). Bảng cũ chưa có ô `reviewed` nào được điền nên thay thế không làm mất công của ai; bản cũ vẫn trong lịch sử git. Vẫn chưa có bản dịch nào được người bản ngữ duyệt.
- Cập nhật 2026-12-27: theo yêu cầu "tự dịch độc lập", 5 bản dịch AI mới (mỗi ngôn ngữ một lượt, chỉ từ tiếng Anh) cho 107 chuỗi puzzle đã được đối chiếu với bản hiện có: trùng es 81, pt 77, id 63, th 46, ja 47. Không tìm thấy lỗi rõ ràng nên KHÔNG đổi `app_translations.dart`; các chỗ lệch nằm ở `doc/task/evidence/LOW-07-translation-review/independent-ai-pass/` để người bản ngữ cân nhắc. Đây là cùng loại nguồn (mô hình AI) nên không thay thế duyệt bản ngữ; LOW-07 vẫn mở.
