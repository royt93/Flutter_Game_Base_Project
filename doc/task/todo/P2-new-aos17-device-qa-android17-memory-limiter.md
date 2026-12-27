---
id: AOS17-06
title: "QA trên thiết bị Android 17: memory limiter, xoay màn hình, màn ≥ 600dp"
type: new
layer: aos17-2026-12-27
priority: P2
effort: M
source: "doc/audit/aos17.MD, giai đoạn 0 và 1, bằng chứng ở audit_report/roy_casual_kit_20261224/evidence/aos17/"
---

## Bối cảnh

Đã thêm đọc `ApplicationExitInfo` (`example/lib/core/exit_info.dart`, `MainActivity.kt`) và chính sách hướng màn hình theo 600dp (`example/lib/core/orientation_policy.dart`). Cả hai chỉ được kiểm bằng test giả lập kênh và build release; CHƯA chạy trên thiết bị Android 17 thật vì Pixel 7 Pro không nối trong phiên này.

## Lưu ý quan sát được gì (2026-12-27)

- App mẫu KHÔNG đăng ký `CrashReporter` (`grep CrashReporter example/lib` chỉ thấy chỗ chuyển tiếp lỗi và `exit_info.dart`), và `dlog()` chỉ in ở bản debug (`kDebugMode`). Vì vậy việc ghi nhận kill do memory limiter **chỉ quan sát được ở bản debug** qua log `roy93~ exit: reason=17 ... memoryLimiter=true`; bản release không in gì.
- Bản release chưa có đường quan sát kết quả trong app mẫu. Test giả lập `CrashReporter` chỉ kiểm hợp đồng chuyển tiếp lỗi, không thay thế bằng chứng release trên máy thật; muốn thêm adapter thử phải hỏi chủ dự án trước.
- Lệnh `adb shell am memory-limiter manual 200` lấy từ prompt aos17; CHƯA kiểm là lệnh tồn tại hay có tác dụng trên bản Android 17 thật. Nếu không được hỗ trợ, ghi CHƯA XÁC MINH và dừng phép thử này. `am kill` chỉ có thể kiểm đường đọc lịch sử thoát, không chứng minh nhận diện memory limiter và không đạt tiêu chí đóng task.
- Không có Crashlytics trong gói, nên mục "gửi `importance`/`rssMb` lên Crashlytics" của prompt chỉ đạt ở mức `CrashReporter.recordError(reason: ...)`.

## Phạm vi

Chỉ chạy và ghi bằng chứng; không đổi mã trừ khi tìm ra lỗi.

## Các bước

1. Nối Pixel 7 Pro, chạy `adb devices -l`; xác minh model, phiên bản Android/API và tiền cảnh bằng `getprop` / `dumpsys window`. Chỉ dùng máy khác khi chủ dự án duyệt riêng; không ghi máy là Android 17 chỉ dựa vào model.
2. Lưu giá trị gốc `font_scale`, `accelerometer_rotation`, `user_rotation`, kích thước và mật độ màn hình. Đọc `adb -s <serial> shell am help` trên đúng bản hệ điều hành trước khi thử lệnh memory limiter.
3. Trước thao tác có thể kết thúc tiến trình, xác nhận phạm vi và tiền cảnh không phải app của người khác. Nếu lệnh được hỗ trợ, mở app mẫu, tạo một lần thoát do memory limiter rồi mở lại bản debug; lưu lịch sử `ApplicationExitInfo` từ hệ điều hành và log `roy93~ exit:` cùng timestamp. Kiểm reason/description, `importance`, RSS; reason khác không được coi là memory limiter. Không xoá dữ liệu giữa các lần mở vì sẽ mất mốc chống đếm lặp.
4. Mở lại lần hai sau khi mốc đã lưu; cùng bản ghi không được báo lặp. Ghi riêng giới hạn: app mẫu không đăng ký `CrashReporter`, nên debug log không chứng minh gửi lỗi từ release.
5. Kiểm chữ 1x/2x và xoay ngang/dọc, lưu ảnh và trạng thái puzzle trước/sau. Màn < 600dp giữ chính sách khoá dọc; chỉ kiểm không khoá hướng và đổi kích thước qua 600dp trên tablet/máy gập có thật. Thiếu thiết bị thì ghi CHƯA XÁC MINH, không thay bằng ép độ phân giải điện thoại.
6. Khôi phục đúng cỡ chữ/hướng/tự xoay ban đầu dù test lỗi. Nếu mất kết nối, ghi bước khôi phục còn chờ và hoàn tất ngay khi máy nối lại.
7. Lưu log/ảnh vào `doc/task/evidence/`, cập nhật `docs/qa/device_matrix.md` với ngày, thiết bị/API, commit, loại build và từng kết quả đạt/lỗi/chưa xác minh.

## Lệnh đã kiểm trước (2026-12-27, chỉ đọc, TECNO Android 14 / API 34)

- `adb -s <serial> shell dumpsys activity exit-info com.galaxyjoy.roycasualkit`: lệnh được chấp nhận và in lịch sử thoát của hệ điều hành; dùng để đối chiếu với log `roy93~ exit:` sau mỗi lần kill. Chưa kiểm đầu ra trên Android 17.
- `adb -s <serial> shell am help | rg -i memory-limiter`: KHÔNG có kết quả trên Android 14, tức `am memory-limiter` không tồn tại ở bản này. Việc nó có trên Android 17 hay có đúng cú pháp `manual 200` vẫn CHƯA XÁC MINH; chạy lệnh trên chính máy Pixel trước khi dùng và ghi nguyên văn kết quả.
- Nếu lệnh không có, dừng phép thử memory limiter, ghi CHƯA XÁC MINH; không dùng `am kill` thay thế làm bằng chứng.

## Lệnh kiểm chứng nhanh

- Log thật chứng minh `reportRecentExits` ghi nhận một lần kill do memory limiter và không đếm lặp sau lần mở thứ hai.

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "QA trên thiết bị Android 17: memory limiter, xoay màn hình, màn ≥ 600dp" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: Đã thêm đọc `ApplicationExitInfo` (`example/lib/core/exit_info.dart`, `MainActivity.kt`) và chính sách hướng màn hình theo 600dp (`example/lib/core/orientation_policy.dart`). Cả hai chỉ được kiểm bằng test giả lập kênh và build release; CHƯA chạy trên thiết bị Android 17 thật vì Pixel 7 Pro không nối trong phiên này.
Phạm vi cho phép: Chỉ chạy và ghi bằng chứng; không đổi mã trừ khi tìm ra lỗi.
Việc cần làm:
1. Nối Pixel 7 Pro, chạy `adb devices -l`; xác minh model, phiên bản Android/API và tiền cảnh bằng `getprop` / `dumpsys window`. Chỉ dùng máy khác khi chủ dự án duyệt riêng; không ghi máy là Android 17 chỉ dựa vào model.
2. Lưu giá trị gốc `font_scale`, `accelerometer_rotation`, `user_rotation`, kích thước và mật độ màn hình. Đọc `adb -s <serial> shell am help` trên đúng bản hệ điều hành trước khi thử lệnh memory limiter.
3. Trước thao tác có thể kết thúc tiến trình, xác nhận phạm vi và tiền cảnh không phải app của người khác. Nếu lệnh được hỗ trợ, mở app mẫu, tạo một lần thoát do memory limiter rồi mở lại bản debug; lưu lịch sử `ApplicationExitInfo` từ hệ điều hành và log `roy93~ exit:` cùng timestamp. Kiểm reason/description, `importance`, RSS; reason khác không được coi là memory limiter. Không xoá dữ liệu giữa các lần mở vì sẽ mất mốc chống đếm lặp.
4. Mở lại lần hai sau khi mốc đã lưu; cùng bản ghi không được báo lặp. Ghi riêng giới hạn: app mẫu không đăng ký `CrashReporter`, nên debug log không chứng minh gửi lỗi từ release.
5. Kiểm chữ 1x/2x và xoay ngang/dọc, lưu ảnh và trạng thái puzzle trước/sau. Màn < 600dp giữ chính sách khoá dọc; chỉ kiểm không khoá hướng và đổi kích thước qua 600dp trên tablet/máy gập có thật. Thiếu thiết bị thì ghi CHƯA XÁC MINH, không thay bằng ép độ phân giải điện thoại.
6. Khôi phục đúng cỡ chữ/hướng/tự xoay ban đầu dù test lỗi. Nếu mất kết nối, ghi bước khôi phục còn chờ và hoàn tất ngay khi máy nối lại.
7. Lưu log/ảnh vào `doc/task/evidence/`, cập nhật `docs/qa/device_matrix.md` với ngày, thiết bị/API, commit, loại build và từng kết quả đạt/lỗi/chưa xác minh.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: Log thật chứng minh `reportRecentExits` ghi nhận một lần kill do memory limiter và không đếm lặp sau lần mở thứ hai.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.
