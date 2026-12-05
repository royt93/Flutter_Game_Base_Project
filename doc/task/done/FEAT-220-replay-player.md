---
id: FEAT-220
title: "Replay player: phát lại ReplayCapsule đã ghi, dừng/tua, bám GameClock"
type: feature
layer: lib/core
priority: P3
effort: M
source: "Đề xuất của Claude 2026-11-23, owner chọn đưa vào backlog"
---

Kit có `ReplayRecorder` (ghi sự kiện với offset đơn điệu từ `start()`), `ReplayCapsule` và `ReproductionCapsule`, nhưng chỉ GHI: không có bộ phát. Game tự phát lại.

## Phạm vi đề xuất

- `ReplayPlayer` thuần Dart: nạp `ReplayCapsule`, `advance(dtSeconds)` (do `GameClock`/`GameTimeController.tick` điều khiển) trả các `ReplayEvent` đến hạn theo thứ tự, `pause/resume`, `seek(offsetMs)` (phát lại từ đầu tới mốc, vì kit không biết trạng thái game), `isFinished`.
- Giữ ranh giới đã ghi trong doc của recorder: kit chỉ phát SỰ KIỆN theo thời gian, deterministic của game là việc của game (RFC trong `replay_recorder.dart`).
- Capsule không tin cậy (import từ ngoài): đi qua đường xác thực sẵn có của `ReplayCapsule`, trả `SdkResult`, không ném.
- Test: thứ tự sự kiện cùng offset ổn định, `advance` lớn vượt nhiều sự kiện, `seek` lùi/tiến, capsule rỗng, `dt` âm/NaN bị từ chối; mutation check.

## Câu hỏi mở

Có hỗ trợ tốc độ phát (bám `GameClock.scale`) ở bản đầu. Đề xuất: có, vì clock đã có `setScale`.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API `ReplayPlayer` (chữ ký, lỗi, biên) trong "Kết quả thực hiện"; trả lời các "Câu hỏi mở" (nếu chưa có owner trả lời, dùng "Đề xuất" ghi trong task và nêu rõ).
- [x] 2. Viết test TRƯỚC (đỏ) cho các trường hợp biên liệt kê trong Phạm vi, rồi viết cài đặt thuần Dart (không import Flutter).
- [x] 3. Đọc `replay_recorder.dart` (offset đơn điệu, RFC determinism) và `game_time_controller.dart` (`tick`, `GameClock.scale`); ghi vào task ranh giới: kit chỉ phát SỰ KIỆN theo thời gian.
- [x] 4. Nạp capsule qua đường xác thực sẵn có của `ReplayCapsule`, trả `SdkResult`, không ném; test capsule hỏng/rỗng.
- [x] 5. Test `seek` lùi/tiến, `advance` lớn vượt nhiều sự kiện (không bỏ sót/trùng), `dt` âm/NaN bị từ chối, tốc độ phát theo `scale`.
- [x] 6. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 7. Mutation check: phá logic chính, test phải đỏ, rồi khôi phục (dùng python/Edit, không dùng sed trên macOS).
- [x] 8. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check` (export công khai mới); ghi CHANGELOG `## Unreleased`.
- [x] 9. Chạy cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả, chuyển file sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Sự kiện cùng offset giữ thứ tự ổn định.
- [x] `advance` không bỏ sót hay phát trùng sự kiện.
- [x] Capsule không hợp lệ không làm ném ngoại lệ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/replay_recorder_test.dart test/core/utils`

## Kết quả thực hiện (2026-12-05)

- API: `ReplayPlayer.load(ReplayCapsule)` / `loadSigned(signedJson, secret)` trả `SdkResult<ReplayPlayer>` (capsule có offset âm hoặc chữ ký sai/bị sửa là `validation`, không ném); `advance(dtSeconds)`, `seek(offsetMs)`, `pause`/`resume`, `setSpeed`, `reset`, `isFinished`, `positionMs`, `durationMs`. Tốc độ phát có hỗ trợ (owner chốt), cùng luật kiểm hợp lệ như `GameClock.setScale` (hữu hạn, > 0).
- Ranh giới: kit chỉ phát SỰ KIỆN đúng lúc, không biết trạng thái game nên `seek` phát lại từ đầu và trả mọi sự kiện đến mốc để game tự áp dụng lại (đã ghi trong dartdoc). Offset bằng nhau giữ thứ tự ghi (khoá phụ theo chỉ số gốc, vì sort của Dart không ổn định).
- Test: 22 test (thứ tự, bước lớn không sót/trùng, 400 sự kiện cùng offset, biên đúng/sai 1ms, seek lùi/tiến/quá cuối/âm, dt âm/NaN/vô cực, capsule rỗng, tốc độ, capsule ký, recorder thật). Mutation check: 8 đột biến, ban đầu 2 sống sót (không giữ thứ tự khi bằng offset, lệch biên) nên đã thêm 2 test rồi cả hai đều bị bắt.
- Chỉ kiểm bằng test host (thuần Dart, không cần thiết bị).
- Showcase: demo trong `widget_showcase_screen.dart` (đặt cuối danh sách, finder cũ được khoá bằng key). Thiết bị: S24U `SM-S928B` chạy `new_widgets_device_test.dart` đạt (log `doc/task/evidence/FEAT-220-228-s24u-new-widgets.log`); riêng ReplayPlayer chỉ test host.
- Cổng: analyze root + example sạch; 4423 test root + 481 test example đạt; API `unchanged` sau snapshot; 5 quality-gate + `dartdoc_coverage_check` sạch.
