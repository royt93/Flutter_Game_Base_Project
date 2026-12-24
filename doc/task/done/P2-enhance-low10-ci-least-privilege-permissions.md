---
id: AUDIT-L10
title: "Khai báo quyền tối thiểu cho ci.yml"
type: enhance
layer: audit-2026-12-24
priority: P2
effort: S
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

`.github/workflows/ci.yml` không có khối `permissions:`; token nhận quyền mặc định của repo. `benchmark.yml:28` cấp `contents: write` và `pull-requests: write`.

## Phạm vi

`.github/workflows/ci.yml` (và rà `benchmark.yml`).

## Các bước

1. Thêm `permissions: contents: read` ở đầu `ci.yml`.
2. Kiểm từng job (`analyze-test`, `quality-gate`, `consumer-smoke`) không cần ghi.
3. Rà `benchmark.yml`: cần ghi để tạo PR không (repo từng chặn Actions tạo PR).

## Lệnh kiểm chứng nhanh

- `Push và xác nhận mọi job CI xanh; `rg '^permissions:' .github/workflows` thấy đủ ba tệp.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Khai báo quyền tối thiểu cho ci.yml" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: `.github/workflows/ci.yml` không có khối `permissions:`; token nhận quyền mặc định của repo. `benchmark.yml:28` cấp `contents: write` và `pull-requests: write`.
Phạm vi cho phép: `.github/workflows/ci.yml` (và rà `benchmark.yml`).
Việc cần làm:
1. Thêm `permissions: contents: read` ở đầu `ci.yml`.
2. Kiểm từng job (`analyze-test`, `quality-gate`, `consumer-smoke`) không cần ghi.
3. Rà `benchmark.yml`: cần ghi để tạo PR không (repo từng chặn Actions tạo PR).
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: Push và xác nhận mọi job CI xanh; `rg '^permissions:' .github/workflows` thấy đủ ba tệp.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- `ci.yml` có `permissions: contents: read, pull-requests: read` ở cấp workflow (`pull-requests: read` cho `dorny/paths-filter`).
- Test mới `test/tool/workflow_permissions_test.dart` (8 test): mọi workflow phải có `permissions:` cấp cao nhất, không dùng `pull_request_target`, `ci.yml` chỉ đọc.
- Đã xác minh trên CI thật (run 51588789027, commit `bfd754f7`): `analyze-test` và `quality-gate` xanh với quyền chỉ đọc, `consumer-smoke` bị bỏ qua theo thiết kế (chỉ chạy hằng tuần).
- Chưa làm (cần chủ dự án quyết): `benchmark.yml` vẫn cấp `contents: write` và `pull-requests: write` trong khi repo chặn Actions tạo PR; hạ quyền này là đổi hành vi workflow khác nên để lại, chưa tự sửa.
