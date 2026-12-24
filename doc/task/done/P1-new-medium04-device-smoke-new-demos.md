---
id: AUDIT-M04
title: "Smoke test trên máy thật cho ba demo mới và các phần dò mìn chưa kiểm"
type: new
layer: audit-2026-12-24
priority: P1
effort: M
source: "doc/audit/audit.MD, báo cáo audit riêng 2026-12-24"
---

## Bối cảnh

Dò mìn (chord, thắng ván, xoay ngang, chữ 2x) và ba màn Block puzzle, Sudoku, Nonogram chỉ có widget test; chưa có bằng chứng chạy máy cho ba màn mới. Phiên audit không chạy smoke vì adb chỉ thấy máy lạ.

## Phạm vi

`example/integration_test/` (thêm test), log vào `evidence/`; không sửa màn hình trừ khi tìm ra lỗi (khi đó tách task riêng).

## Các bước

1. Hỏi chủ dự án máy nào dùng (S24U hay TECNO); kiểm tiền cảnh trước mỗi lần chạm vì máy dùng chung.
2. Viết test tích hợp mở từng màn, thao tác chính, thoát và mở lại để kiểm khôi phục.
3. Chạy với `--dart-define=E2E_TEST=true`, lưu log và ảnh.
4. Ghi kết quả vào `docs/qa/device_matrix.md`.

## Lệnh kiểm chứng nhanh

- ``cd example && flutter test integration_test/<file> -d <máy> --dart-define=E2E_TEST=true` đạt; ảnh màn hình đính kèm.`

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Smoke test trên máy thật cho ba demo mới và các phần dò mìn chưa kiểm" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: Dò mìn (chord, thắng ván, xoay ngang, chữ 2x) và ba màn Block puzzle, Sudoku, Nonogram chỉ có widget test; chưa có bằng chứng chạy máy cho ba màn mới. Phiên audit không chạy smoke vì adb chỉ thấy máy lạ.
Phạm vi cho phép: `example/integration_test/` (thêm test), log vào `evidence/`; không sửa màn hình trừ khi tìm ra lỗi (khi đó tách task riêng).
Việc cần làm:
1. Hỏi chủ dự án máy nào dùng (S24U hay TECNO); kiểm tiền cảnh trước mỗi lần chạm vì máy dùng chung.
2. Viết test tích hợp mở từng màn, thao tác chính, thoát và mở lại để kiểm khôi phục.
3. Chạy với `--dart-define=E2E_TEST=true`, lưu log và ảnh.
4. Ghi kết quả vào `docs/qa/device_matrix.md`.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `cd example && flutter test integration_test/<file> -d <máy> --dart-define=E2E_TEST=true` đạt; ảnh màn hình đính kèm.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện (một phần, task còn mở)

- Chủ dự án chọn máy OPPO CPH1989 (Android 11, máy thật). Trước khi chạy đã kiểm tiền cảnh: chỉ có launcher, không app lạ.
- Test mới `example/integration_test/puzzle_demos_device_test.dart` (7 test: Dò mìn, Block puzzle, Sudoku, Nonogram, KenKen, Nối chữ, Đề theo ngày; mở, thao tác chính, thoát, mở lại để kiểm khôi phục). Chạy hai lần trên máy thật: 7/7 đạt cả hai lần, đầu tiên ngay lần chạy đầu.
- Dò mìn đã có bằng chứng máy thật cho chord (thua khi cờ sai), thắng ván và khôi phục ván thắng. Log: `doc/task/evidence/MEDIUM-04-oppo-puzzle-demos.log`; hàng mới trong `docs/qa/device_matrix.md`.
- **Chưa xác minh trên máy thật: xoay ngang và chữ 2x.** Thử `adb shell settings put system ...` bị `SecurityException` (shell không có quyền WRITE_SETTINGS trên máy này); cài đặt xoay không bị đổi (kiểm lại: accelerometer_rotation=1, user_rotation=0). Cả hai lần chạy đều ở chế độ dọc. Cần người xoay máy tay (hoặc máy khác cho phép) rồi chạy lại cùng lệnh; test không phụ thuộc hướng. Widget test vẫn phủ ngang/2x nhưng đó không phải bằng chứng máy thật.
- Ảnh chụp màn hình: không có (test chạy qua `flutter test`, máy trở về launcher sau khi xong).
- App debug còn cài trên máy OPPO (chưa gỡ, theo thông lệ các lần trước).

## Kết quả thực hiện (bổ sung, Pixel 7 Pro, chữ 2x)
- Máy: Pixel 7 Pro (chủ dự án gõ "dùng pixel", chọn chạy đè lên game đang mở). Đặt `font_scale` 2.0 bằng adb (Pixel cho phép), chạy xong trả về 1.0, xoay tự động bật lại.
- Chữ 2x: 7/7 đạt ở 5 trong 6 lần chạy. Lần 1 hỏng 3 test (tìm chữ `Mine hit!`, `Found: 1`, `Fingerprint ...`), chưa tìm ra nguyên nhân; 5 lần chạy lại đều đạt. Không khẳng định đã hiểu lỗi này.
- Ngang: KHÔNG kiểm được trên máy thật. `example/lib/main.dart:56` khoá `portraitUp`; thăm dò trong lúc chạy cho thấy máy vẫn ở rotation 0 dù đã khoá xoay ngang bằng `cmd window user-rotation lock 1`. Phần ngang chỉ có widget test viewport sweep (không phải bằng chứng máy thật).
- Bằng chứng: `doc/task/evidence/MEDIUM-04-pixel7pro-puzzle-demos-2x.log`; hàng mới trong `docs/qa/device_matrix.md`.
- Kết luận: đóng task với hai giới hạn trên ghi rõ (ngang N/A do app khoá dọc; 1 lần hỏng chưa giải thích).

## Kết quả thực hiện (bổ sung 2, ngang thật trên Pixel 7 Pro)
- Ngang đã kiểm trên máy thật: thêm `--dart-define=LANDSCAPE=true` vào `example/integration_test/puzzle_demos_device_test.dart` (test tự gọi `SystemChrome.setPreferredOrientations` sang ngang; app không đổi). Chạy 7/7 đạt ở khung nhìn thật 3120x1440, chữ 2.0 (test in `VIEW ...` làm bằng chứng). Log: `doc/task/evidence/MEDIUM-04-pixel7pro-puzzle-demos-landscape-2x.log`.
- Cải chính mục trên: "ngang không kiểm được" chỉ đúng khi dùng khoá xoay của hệ điều hành; app khoá dọc nên phải đổi hướng từ trong test.
- Lần hỏng đầu tiên: chạy thêm 9 lần đầy đủ (cài mới, 2x, có và không khoá xoay ngang trước khi chạy) đều 7/7. Không tái hiện được; nguyên nhân vẫn chưa biết.
