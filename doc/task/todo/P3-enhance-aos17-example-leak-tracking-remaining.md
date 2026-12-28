---
id: AOS17-08
title: "Bật leak tracking cho example/test: xử lý các nhóm rò rỉ còn lại"
type: enhance
layer: aos17-2026-12-27
priority: P3
effort: M
source: "audit_report/roy_casual_kit_20261224/AOS17_REPORT.md mục phân loại 34 file rò rỉ; bằng chứng evidence/aos17/example_leak_probe.log"
---

## Bối cảnh

Package gốc đã bật `LeakTesting` (ENH-117), `example/test` (42 file) thì chưa. Thử bật tạm bằng `flutter_test_config.dart` cho 34/42 file lỗi `notDisposed` ở `tearDownAll` (829 test vẫn đạt). Nhóm `SpriteArenaGame` (13 `ValueNotifier` không `dispose()` trong `onRemove()`) đã sửa kèm test đỏ→xanh, mutation 13/13.

Các nhóm CHƯA xử lý, chưa phân loại chắc chắn:
- `NotifyingVector2`, `Transform2D` (nội bộ Flame; nguồn chưa xác minh).
- `ValueNotifier<int>`, `ValueNotifier<PrefixReplace?>`: là trường của `StorageService` (`lib/core/storage_service.dart:210,220`), có `dispose()` trong `onClose()` (dòng 231-233). Nhiều khả năng test không đóng service; chưa kiểm `Get.reset` có gọi `onClose` không.
- `Image` (chỉ ở test Arena), `CurvedAnimation` (`settings_screen_test` 50, `number_puzzle_screens_test` 4, `tents_screen_test` 2, `merge_slide_screen_test` 2): nguồn tạo chưa rõ; widget của package đều sạch khi chạy leak tracking riêng ở gốc.

## Tiến độ (2026-12-28)

- Probe toàn bộ example với `withCreationStackTrace` bị treo hơn 22 giờ (log ~379 MB); đã dừng. Dùng probe nhỏ có hạn cứng thay thế (`evidence/aos17/leak_small*_20261228_*.log`).
- Đã phân loại bằng stack: `StorageService` do test dọn bằng `Get.reset()` (chỉ `_singl.clear()`, không `onClose`); `CurvedAnimation` do `GetPageRouteTransitionMixin.buildPageTransitions` (`get_transition_mixin.dart:408`); `NotifyingVector2`/`Transform2D` do Flame `Viewport`. `Image`: nguồn CHƯA xác minh.
- Đã sửa: `tearDown` của `home_screen_test.dart` và `settings_screen_test.dart` gọi `Get.delete<StorageService>(force: true)` trước `Get.reset()`. Hai ca đỏ→xanh với LeakTesting; 3 file test thường vẫn xanh. KHÔNG có cấu hình leak tracking vĩnh viễn nên chưa có bảo vệ hồi quy.
- Còn lại: dọn `StorageService` ở các file test khác, nguồn `Image`, và quyết định cách xử lý `CurvedAnimation` (GetX) và Flame trước khi bật `LeakTesting` thường trực.

## Tiến độ (2026-12-28, vòng 2)

- Chạy leak tracking TỪNG file với hạn cứng (240 giây, 16 MiB): 42 file, 9 sạch, 33 có `notDisposed`, 2 file bị dừng (`sprite_arena_demo_screen_test`, `widget_showcase_screen_test`, chưa có số).
- Đã bật `enableLeakTracking()` trong `main()` của **37 file** (`example/test/support/leak_tracking.dart`): 9 file sạch, 13 file dọn `StorageService` bằng `resetGet()`, 15 file chỉ còn rác của GetX route transition được ignore theo ĐÚNG số đo (`ValueNotifier<String?>` 1, `CurvedAnimation` 2; `number_puzzle_screens_test` 2 và 4). Thêm số lượng nào khác là file đỏ.
- Phát hiện **4 rò rỉ thật trong app mẫu**, đã sửa (test đỏ→xanh, mutation 4/4): `analytics_ack_demo_screen.dart` (`_storage`), `widget_showcase_screen.dart` (`_analyticsDemoStorage`), `cookbook_screen.dart` (tile AchievementSyncSeam và tile RoyCasualKitTestFixture) không đóng `StorageService` tự tạo.
- Toàn bộ example 830/830 đạt, 2:50 (mốc trước 3:46); `flutter analyze` sạch.
- KHÔNG bật cho: 3 file Flame (`game_demo_screen_test`, `settings_screen_test`, `sprite_arena_game_test`) và 2 file bị dừng. Lý do: Flame `Viewport`/`Transform2D`/`TiledAtlas` tự để lại hàng chục nghìn đối tượng, log hàng trăm MB, và ignore theo lớp (`Image`, `NotifyingVector2`) sẽ che rò rỉ thật. Nguồn `ValueNotifier<bool>` ở 4 file Flame chưa đọc.
- Còn mở: 5 file trên, và nếu muốn bật thường trực ở `flutter_test_config.dart` thì phải xử lý Flame trước. Giữ task ở `todo`.

## Phạm vi

`example/test/`, `example/lib/game/`, `example/lib/screens/`. Không đổi mã `lib/` của package.

## Các bước

1. Chạy lại thử bật `LeakTesting` bằng cấu hình tạm; bật `withCreationStackTrace` để biết nơi tạo `Image`, `CurvedAnimation`, `NotifyingVector2`.
2. Phân loại từng nhóm: rò rỉ thật trong app mẫu, singleton GetX do test không đóng, hay nội bộ thư viện ngoài.
3. Rò rỉ thật: viết test đỏ trước rồi sửa. Artefact test: thêm đóng service trong `tearDown`. Nội bộ thư viện ngoài: ghi ngoại lệ có lý do bằng `LeakTesting.settings.withIgnored`.
4. Chỉ commit `example/test/flutter_test_config.dart` khi toàn bộ example test xanh với leak tracking bật.

## Lệnh kiểm chứng nhanh

- `cd example && flutter test --no-pub --exclude-tags slow` xanh với `LeakTesting.enable()` trong `test/flutter_test_config.dart`.

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Bật leak tracking cho example/test: xử lý các nhóm rò rỉ còn lại" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: bật thử LeakTesting cho example/test làm 34/42 file lỗi notDisposed. Nhóm SpriteArenaGame đã sửa. Còn: NotifyingVector2/Transform2D (Flame), ValueNotifier của StorageService, Image (test Arena), CurvedAnimation (settings, puzzle screens).
Phạm vi cho phép: `example/test/`, `example/lib/game/`, `example/lib/screens/`. Không đổi `lib/` của package.
Việc cần làm:
1. Chạy lại thử với withCreationStackTrace để biết nơi tạo từng nhóm.
2. Phân loại: rò rỉ thật, artefact test (singleton GetX), hay nội bộ thư viện ngoài.
3. Rò rỉ thật: test đỏ trước rồi sửa. Artefact test: đóng service trong tearDown. Thư viện ngoài: withIgnored kèm lý do.
4. Chỉ thêm example/test/flutter_test_config.dart khi toàn bộ example test xanh.
Quy tắc: viết test trước và xác nhận đỏ; mutation check cho mỗi sửa; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `cd example && flutter test --no-pub --exclude-tags slow` xanh với LeakTesting.enable().
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.
