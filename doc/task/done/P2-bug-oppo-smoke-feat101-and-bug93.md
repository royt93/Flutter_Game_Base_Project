---
id: OPPO-01
title: "Điều tra FEAT-101 và BUG-93 lỗi ổn định trên OPPO CPH1989 (Android 11)"
type: bug
layer: device-smoke-2026-12-30
priority: P2
effort: M
source: "audit_report/roy_casual_kit_20261224/evidence/aos17/oppo_smoke_20261228/flame_two_cases_v2_compare_20261230.json"
---

## Bối cảnh

Khi chạy smoke các ca Flame trên máy mặc định OPPO `CPH1989` (serial `FUJZIFIR7DQCNRWW`, Android 11, font 1.15, hoạt ảnh 1.0), hai ca sau lỗi cả ở bản trước sửa cache (`bc391193`) lẫn bản có sửa cache `RoyGame.onDispose` (2 vòng mỗi bản, 4/4 lượt lỗi):

1. **`FEAT-101: Sprite Arena joystick and attack button interactive on device`** (`example/integration_test/app_boot_test.dart`):
   - 3/4 lượt (1 lượt `bc391193`, 2 lượt sau sửa cache) lỗi ở dòng 682: `expect(player.isAttacking, isTrue)` trả `false` ngay sau `await tester.tap(attackBtn); await tester.pump(const Duration(milliseconds: 50));`.
   - 1/4 lượt (`bc391193` vòng 2) qua dòng 682 nhưng lỗi ở dòng 758: `expect(target.alive, isFalse)` trả `true`.
2. **`BUG-93: GameDemo subscription cleanup + tagged asset session lifecycle wiring survive real navigation on device`** (`example/integration_test/app_boot_test.dart:1694`):
   - 4/4 lượt lỗi ở `_goToWidgetShowcase` (`app_boot_test.dart:55`): không tìm thấy `WidgetShowcaseScreen` sau khi bấm `NeonButton.at(1)` từ Home sau `_popToHome(tester)`. Nghi vấn nút ở Home đang nằm ngoài màn hình hoặc route `MiniGameHubScreen`/`GameDemoScreen` chưa đóng hết khi `Get.back()` trong `_popToHome`.

## Phạm vi

`example/integration_test/app_boot_test.dart`, `example/lib/screens/sprite_arena_demo_screen.dart`, `example/lib/screens/home_screen.dart`. Không sửa logic `lib/` nếu chưa có bằng chứng lỗi thuộc package.

## Các bước

1. Kiểm tra trên OPPO (`FUJZIFIR7DQCNRWW`, Android 11; kiểm tiền cảnh trước khi chạy) xem sau `_popToHome(tester)` tại `BUG-93` màn đang hiển thị thực tế là gì và `NeonButton.at(1)` có phải nút Widget Showcase trên màn hình `1080x2340` với font `1.15` hay không.
2. Kiểm tra tại `FEAT-101` vì sao `tester.tap(attackBtn)` không kích hoạt tấn công hoặc thời lượng `50ms`/`250ms` chưa đủ trên OPPO.
3. Viết test/repro chứng minh nguyên nhân gốc trước khi sửa, xác nhận sửa xong chạy lại 2 vòng liên tiếp trên OPPO đạt 2/2, cài đặt máy giữ nguyên, gỡ gói `com.galaxyjoy.roycasualkit` sau khi chạy.

## Lệnh kiểm chứng nhanh

- `cd example && flutter test --no-pub integration_test/app_boot_test.dart -d FUJZIFIR7DQCNRWW --dart-define=E2E_TEST=true --name "FEAT-101: Sprite Arena joystick|BUG-93: GameDemo subscription cleanup"` đạt 2 vòng liên tiếp.

## Prompt Loop Feature

Sao chép nguyên khối dưới đây để chạy lặp (mỗi vòng làm đúng task này, không mở rộng phạm vi):

```text
Làm task "Điều tra FEAT-101 và BUG-93 lỗi ổn định trên OPPO CPH1989 (Android 11)" trong repo roy_casual_kit, chỉ trên nhánh main, chỉ dùng tiếng Việt cho phần giải thích (mã, đường dẫn, lệnh giữ nguyên).
Bối cảnh: Đối chứng 4/4 lượt trên OPPO (cả trước và sau sửa cache `bc391193`) đều lỗi FEAT-101 (dòng 682 `player.isAttacking` hoặc 758 `target.alive`) và BUG-93 (dòng 55 `_goToWidgetShowcase` không thấy `WidgetShowcaseScreen`).
Phạm vi cho phép: `example/integration_test/app_boot_test.dart`, `example/lib/screens/sprite_arena_demo_screen.dart`, `example/lib/screens/home_screen.dart`. Không sửa `lib/` nếu chưa có bằng chứng lỗi thuộc package.
Việc cần làm:
1. Điều tra nguyên nhân gốc của FEAT-101 (dòng 682, 758) và BUG-93 (dòng 55 sau `_popToHome`) trên OPPO, giữ nguyên cài đặt hệ thống và kiểm tiền cảnh trước.
2. Viết test/repro xác nhận lỗi trước khi sửa; chỉ sửa đúng nguyên nhân gốc (cấm nới assertion để che lỗi).
3. Chạy lại hai ca trên OPPO 2 vòng liên tiếp đạt, rồi chạy example test và analyze.
Quy tắc: viết test trước và xác nhận đỏ; không đổi logic ngoài phạm vi; mọi lựa chọn có từ hai hướng đáng kể phải hỏi qua AskUserQuestion (multi-choice, đề xuất tối ưu, ưu nhược điểm); không bao giờ xoá keystore hay ghi đè lịch sử git công khai khi chưa có xác nhận riêng.
Lệnh kiểm chứng: `cd example && flutter test --no-pub integration_test/app_boot_test.dart -d FUJZIFIR7DQCNRWW --dart-define=E2E_TEST=true --name "FEAT-101: Sprite Arena joystick|BUG-93: GameDemo subscription cleanup"` đạt 2 vòng liên tiếp.
Lặp lại cho tới khi đạt TÍN HIỆU KẾT THÚC bên dưới, rồi dừng.
```

### Tín hiệu kết thúc vòng lặp (End Loop Criteria)

1. Audit lại toàn bộ thay đổi của vòng này và tự chấm điểm trên thang **10 điểm** (nêu lý do từng điểm bị trừ).
2. Bổ sung đầy đủ **Unit Test + Widget Test + Integration Test** cho mọi trường hợp liên quan (rỗng, null, sai định dạng, giá trị cực đại, mất mạng/timeout nếu áp dụng; không áp dụng thì ghi rõ lý do).
3. Chạy **Smoke Test trên thiết bị thật hoặc giả lập** có bằng chứng lưu lại (log, ảnh); xác nhận không có quảng cáo thật (gói này không có SDK quảng cáo; vẫn ghi nhận trong log). Nếu chưa có máy chủ dự án chỉ định thì dừng và hỏi, không tự chọn máy.
4. **CHỈ KHI** tính năng chạy đúng và điểm tự chấm **> 9/10** mới được commit và push, đồng thời chuyển file task này từ `doc/task/todo/` sang `doc/task/done/` kèm mục "Kết quả thực hiện" trung thực. Nếu điểm từ 9 trở xuống: không commit, ghi lại phần còn thiếu và làm vòng tiếp theo.

## Kết quả thực hiện (2026-12-30)

Không lỗi nào do bản sửa cache; có ba nguyên nhân:

- **BUG-93:** `_goToWidgetShowcase` chạm nút khi Home còn đang cuộn (nút ở y = -24.5, ngoài màn hình). Sửa test: `ensureVisible` trước khi chạm.
- **FEAT-101, dòng 682:** đòn đánh chỉ 200 ms thời gian thật, một lần `pump(50ms)` trên OPPO mất 177-236 ms (đo bằng log tạm). Sửa test: assert ngay sau cú chạm.
- **FEAT-101, nút tạm dừng:** ô mở `DebugQaOverlay` (48x48, góc trên phải, bản debug/profile) nuốt cú chạm vào nút bên dưới. Sửa `lib/`: `HitTestBehavior.translucent`; test widget đỏ rồi xanh.
- Kiểm chứng trên OPPO `CPH1989`: 7 ca game (gồm FEAT-101, BUG-93) đạt 7/7 ở 2 vòng liên tiếp. Test gốc 6.034, example 830, analyze sạch.
- Chưa làm: chưa chạy toàn bộ `app_boot` trên OPPO. Tự chấm 9,5/10.
