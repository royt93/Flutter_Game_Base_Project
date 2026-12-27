---
id: AOS17-04
title: "Đo phần trăm optimization của R8 và chốt số liệu cho mốc 15/02/2027"
type: enhance
layer: aos17-2026-12-27
priority: P2
effort: S
source: "doc/audit/aos17.MD, giai đoạn 0 và 1, bằng chứng ở audit_report/roy_casual_kit_20261224/evidence/aos17/"
---

## Bối cảnh

Đã đo trên AAB release 2026-12-27: obfuscation 91,3% (1509/1653 lớp đổi tên), shrink 78,1% số lớp (proxy từ `usage.txt`), DEX 1,43 MiB (< ngưỡng 10 MB). Phần trăm optimization CHƯA ĐO: AGP 8.9.1 không sinh `r8.json`. Không có cờ nguy hiểm (`-dontobfuscate`, `-dontshrink`, `-dontoptimize`, `-keep class ** `) trong `configuration.txt`.

## Phạm vi

`audit_report/.../evidence/aos17/`; có thể thêm cấu hình đo vào `example/android/` nếu AGP cho phép.

## Các bước

1. Tìm cách lấy số optimization thật (task `analyzeReleaseR8Config` nếu AGP hỗ trợ, hoặc so sánh DEX có/không `proguard-android-optimize.txt`).
2. Nếu không đo trực tiếp được, ghi rõ lý do và dùng số proxy, KHÔNG tự công bố ≥ 25%.
3. Lưu số liệu vào evidence và báo cáo audit.

## Lệnh kiểm chứng nhanh

- Có con số optimization kèm lệnh tái hiện, hoặc kết luận trung thực rằng không đo được.

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Đo phần trăm optimization của R8 và chốt số liệu cho mốc 15/02/2027" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: Đã đo trên AAB release 2026-12-27: obfuscation 91,3% (1509/1653 lớp đổi tên), shrink 78,1% số lớp (proxy từ `usage.txt`), DEX 1,43 MiB (< ngưỡng 10 MB). Phần trăm optimization CHƯA ĐO: AGP 8.9.1 không sinh `r8.json`. Không có cờ nguy hiểm (`-dontobfuscate`, `-dontshrink`, `-dontoptimize`, `-keep class ** `) trong `configuration.txt`.
Phạm vi cho phép: `audit_report/.../evidence/aos17/`; có thể thêm cấu hình đo vào `example/android/` nếu AGP cho phép.
Việc cần làm:
1. Tìm cách lấy số optimization thật (task `analyzeReleaseR8Config` nếu AGP hỗ trợ, hoặc so sánh DEX có/không `proguard-android-optimize.txt`).
2. Nếu không đo trực tiếp được, ghi rõ lý do và dùng số proxy, KHÔNG tự công bố ≥ 25%.
3. Lưu số liệu vào evidence và báo cáo audit.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: Có con số optimization kèm lệnh tái hiện, hoặc kết luận trung thực rằng không đo được.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện

- AGP 8.9.1 không sinh `r8.json`, nên KHÔNG đo được chỉ số optimization theo định nghĩa của Google Play (định nghĩa chính xác chưa được kiểm chứng ở đây).
- Làm thí nghiệm thay thế có hoàn tác: cùng mã nguồn, chỉ thêm `-dontoptimize` vào `android/app/proguard-rules.pro` tạm (đã xoá sau khi build; `configuration.txt` của lần thử xác nhận cờ có hiệu lực). Kết quả (AAB release, 2026-12-27): mặc định 1.502.428 byte DEX, 11.477 method, 1.553 lớp; với `-dontoptimize` 2.082.228 byte, 19.273 method, 2.873 lớp. Tác động của optimization: **giảm 27,8% dung lượng DEX, 40,5% method, 45,9% lớp**.
- Đây là SỐ GẦN ĐÚNG (proxy), không phải chỉ số của Google. KHÔNG được báo cáo là "optimization ≥ 25%". Số liệu cùng obfuscation 91,3% và shrink 78,1% (theo lớp) cho thấy R8 đang làm việc đầy đủ và DEX 1,43 MiB thấp xa ngưỡng 10 MB.
- Không có cờ nguy hiểm trong `configuration.txt` của bản mặc định.
- Bằng chứng: `audit_report/.../evidence/aos17/r8_optimization_proxy.txt`, `r8_configuration_release_dontoptimize_experiment.txt`, `build_aab_release_dontoptimize_experiment.log`.
- Việc còn lại nếu chủ dự án cần số chính thức: lấy chỉ số trong Play Console sau khi tải bản dựng lên, hoặc nâng AGP khi Flutter hỗ trợ (task AOS17-02).

