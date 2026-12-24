---
id: AUDIT-I01
title: "Ý tưởng: lệnh "kit doctor" chạy mọi cổng chất lượng một lần và cảnh báo sớm"
type: idea
layer: audit-2026-12-24
priority: P3
effort: M
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

Hiện có nhiều lệnh rời (`api_compatibility`, bốn cổng chất lượng, `release_readiness_check`) và những số đo có hạn dùng (số đo thiết bị). Cần một nơi xem sức khoẻ dự án trước khi phát hành.

## Phạm vi

`tool/` (lệnh mới), không đổi API công khai.

## Các bước

1. Thiết kế `dart run tool/kit_doctor.dart` gom: analyze, cổng chất lượng, trạng thái cây git, hạn dùng số đo, trạng thái CI gần nhất.
2. In bảng PASS/WARN/FAIL kèm gợi ý sửa; mã thoát khác 0 khi FAIL.
3. Hỏi chủ dự án phạm vi (có gọi `gh` hay không).

## Lệnh kiểm chứng nhanh

- ``dart run tool/kit_doctor.dart` trả PASS trên `main` sạch và FAIL có thông báo rõ khi giả lập một cổng đỏ.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Ý tưởng: lệnh "kit doctor" chạy mọi cổng chất lượng một lần và cảnh báo sớm" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: Hiện có nhiều lệnh rời (`api_compatibility`, bốn cổng chất lượng, `release_readiness_check`) và những số đo có hạn dùng (số đo thiết bị). Cần một nơi xem sức khoẻ dự án trước khi phát hành.
Phạm vi cho phép: `tool/` (lệnh mới), không đổi API công khai.
Việc cần làm:
1. Thiết kế `dart run tool/kit_doctor.dart` gom: analyze, cổng chất lượng, trạng thái cây git, hạn dùng số đo, trạng thái CI gần nhất.
2. In bảng PASS/WARN/FAIL kèm gợi ý sửa; mã thoát khác 0 khi FAIL.
3. Hỏi chủ dự án phạm vi (có gọi `gh` hay không).
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `dart run tool/kit_doctor.dart` trả PASS trên `main` sạch và FAIL có thông báo rõ khi giả lập một cổng đỏ.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- Chủ dự án chọn phạm vi: cục bộ mặc định, `--ci` tùy chọn mới gọi `gh`.
- `tool/kit_doctor.dart`: chạy `flutter analyze`, cổng API, 6 cổng chất lượng (trong đó `perf` thành WARN khi số đo sắp hết hạn), kiểm tra cây git (nhánh, file chưa commit, commit chưa đẩy), và với `--ci` đọc run CI mới nhất (FAIL chỉ khi run mới nhất đỏ; chạy dở, `gh` thiếu hay không phải HEAD là WARN). Bảng PASS/WARN/FAIL kèm `fix:`; thoát 1 khi có FAIL, 64 khi dùng sai (`--only` tên lạ).
- Chạy thật trên repo: 8 PASS, 2 WARN (cây git bẩn, CI đang chạy), 0 FAIL, khoảng 9 giây. Test `test/tool/kit_doctor_test.dart` 28 test dùng bộ chạy giả để mô phỏng cổng đỏ, `gh` thiếu, không có upstream, v.v. Đột biến 19 điểm: 5 sống sót vòng đầu, đã thêm test (1 file/1 commit, upstream lỗi, "no CI run", gợi ý nhiều dòng) và bắt hết.
- Không đổi API công khai; thêm một dòng vào CLAUDE.md (Commands) và CHANGELOG Unreleased.
