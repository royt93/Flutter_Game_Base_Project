---
id: AUDIT-L06
title: "Nâng độ phủ test cho scene_wipe_geometry (44,4%)"
type: enhance
layer: audit-2026-12-24
priority: P2
effort: S
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

`lib/presentation/widgets/common/scene_wipe_geometry.dart` chỉ phủ 16/36 dòng; dòng 36 đến 63 chưa chạy.

## Phạm vi

`lib/presentation/widgets/common/scene_wipe_geometry.dart` (chỉ thêm test), `test/widget/common/`.

## Các bước

1. Viết test hình học thuần với tỉ lệ 0, 0.5, 1, mọi hướng, kích thước 0 và rất nhỏ.
2. Kiểm tra kết quả so với công thức viết tay độc lập.
3. Chạy đột biến vài biểu thức chính để chắc test bắt được.

## Lệnh kiểm chứng nhanh

- ``flutter test --coverage test/widget/common` rồi đọc `coverage/lcov.info`: file này phải trên 90%.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Nâng độ phủ test cho scene_wipe_geometry (44,4%)" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: `lib/presentation/widgets/common/scene_wipe_geometry.dart` chỉ phủ 16/36 dòng; dòng 36 đến 63 chưa chạy.
Phạm vi cho phép: `lib/presentation/widgets/common/scene_wipe_geometry.dart` (chỉ thêm test), `test/widget/common/`.
Việc cần làm:
1. Viết test hình học thuần với tỉ lệ 0, 0.5, 1, mọi hướng, kích thước 0 và rất nhỏ.
2. Kiểm tra kết quả so với công thức viết tay độc lập.
3. Chạy đột biến vài biểu thức chính để chắc test bắt được.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `flutter test --coverage test/widget/common` rồi đọc `coverage/lcov.info`: file này phải trên 90%.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- Test mới `test/widget/common/scene_wipe_geometry_test.dart` (19 test, thuần hình học, không dựng widget): `sceneWipeMaxRadius` (từng góc là góc xa nhất, tâm ở góc, kích thước 0), mốc tiến độ ≤0 / ≥1 / kẹp ngoài [0,1], `fade`, `iris`, `diamond`, `star`.
- Giá trị mong đợi tính tay độc lập (Pythagoras, sin/cos 18°/54°), không gọi lại mã đang test. `Path` lưu float32 nên dung sai 1e-3.
- Độ phủ file: 35/36 dòng (trước 16/36). Dòng 36 (`case SceneWipeShape.fade`) là mã chết: dòng 29 đã trả về cho `fade` trước khi vào `switch`; không sửa mã chạy trong task này.
- Đột biến: 18 điểm, 17 bị bắt. 1 sống sót là đột biến tương đương (đổi dấu `cos` chỉ lật ngôi sao qua trục dọc, hình đối xứng nên tập đỉnh y hệt). Vòng đầu sống sót thêm 3 (hệ số 0.45, hai góc của hộp), đã thêm test bắt được.
