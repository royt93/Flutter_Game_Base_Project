---
id: FEAT-221
title: "Wave/spawn scheduler thuần Dart (lịch spawn theo thời gian và wave, seeded, bám GameClock)"
type: feature
layer: lib/core
priority: P4
effort: M
source: "Đề xuất của Claude 2026-11-23, owner chọn đưa vào backlog"
---

Quét `lib`: không có spawner/wave. Cần cho shooter, tower defense, survival; kết hợp `pooled_component` (đã có) và `GameClock`.

## Phạm vi đề xuất

- `WaveSchedule` thuần Dart: danh sách wave, mỗi wave có danh sách `SpawnEntry(kind, count, interval, startOffsetMs)`; `advance(dtSeconds)` trả danh sách spawn đến hạn; `SeededRandom` cho biến thiên; `currentWave`, `isFinished`; `toJson/fromJson` để lưu giữa chừng.
- Validate bằng `ArgumentError` (count/interval > 0); dữ liệu từ remote config qua `SdkResult`.
- Test: thứ tự spawn theo thời gian, `advance` lớn (không bỏ sót, không trùng), tái lập với cùng seed, lưu rồi tiếp tục cho cùng kết quả; mutation check.

## Rủi ro đã nêu

Gần FEAT-215/217, dễ phình thành engine. Làm SAU hai task đó và chỉ phát hành phần lịch, không có thực thể/AI.

## Câu hỏi mở

Spawn theo thời gian tuyệt đối hay theo "khi wave trước hết kẻ địch". Đề xuất: thời gian trước; điều kiện hết kẻ địch do game phát sự kiện `nextWave()` thủ công.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API `WaveSchedule` (chữ ký, lỗi, biên) trong "Kết quả thực hiện"; trả lời các "Câu hỏi mở" (nếu chưa có owner trả lời, dùng "Đề xuất" ghi trong task và nêu rõ).
- [x] 2. Viết test TRƯỚC (đỏ) cho các trường hợp biên liệt kê trong Phạm vi, rồi viết cài đặt thuần Dart (không import Flutter).
- [x] 3. CHỈ làm sau FEAT-215 và FEAT-217 (xem chỉ mục backlog); phát hành phần lịch, không có thực thể/AI.
- [x] 4. Test `advance` lớn không bỏ sót/trùng spawn, cùng seed cho cùng chuỗi, save giữa chừng (`toJson/fromJson`) rồi tiếp tục cho cùng kết quả, `count/interval <= 0` là `ArgumentError`.
- [x] 5. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 6. Mutation check: phá logic chính, test phải đỏ, rồi khôi phục (dùng python/Edit, không dùng sed trên macOS).
- [x] 7. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check` (export công khai mới); ghi CHANGELOG `## Unreleased`.
- [x] 8. Chạy cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả, chuyển file sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Không bỏ sót hay trùng spawn dù `dt` lớn.
- [x] Tiếp tục sau khôi phục cho kết quả y hệt chạy liền.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils`

## Kết quả thực hiện

- API: `SpawnEntry(kind, count, intervalMs, startOffsetMs = 0, jitterMs = 0)`, `Wave(entries)`, `Spawn(kind, waveIndex, atMs)`, `WaveSchedule({waves, seed})` với `advance(deltaMs) -> List<Spawn>`, `nextWave() -> bool`, `currentWave`, `isFinished`, `waveElapsedMs`, `toJson()`, `restoreFrom(json) -> SdkResult<void>`; `SpawnEntry.fromJson(untrusted) -> SdkResult<SpawnEntry>`. Thời gian dùng mili giây số nguyên (không dùng số thực nên không lệch khi cắt bước).
- Quyết định owner: wave kế tiếp bắt đầu theo thời gian (khi spawn cuối của wave hiện tại đến hạn); game gọi `nextWave()` để đi sớm, khi đó các spawn còn lại của wave hiện tại bị bỏ.
- Tái lập: cùng seed và cùng chuỗi `advance`/`nextWave` cho cùng kết quả, dù chia thời gian thành bước lớn hay nhỏ (kiểm với bước 1, 7, 50, 333, 1000, 5000 và một bước khổng lồ). Mọi jitter được rút trước khi wave bắt đầu nên cắt bước không đổi chuỗi ngẫu nhiên; mục có jitter 0 không dùng bộ ngẫu nhiên.
- Lưu và tiếp tục: `toJson` giữ seed, wave, thời gian, trạng thái ngẫu nhiên và danh sách spawn đang chờ; kiểm nạp lại tại mọi mốc 250ms của một lịch 9 giây cho kết quả y hệt. `restoreFrom` không ném lỗi và không thay đổi gì khi lỗi: sai kiểu/thiếu trường, seed khác, wave ngoài phạm vi, thời gian âm, trạng thái ngẫu nhiên hỏng hoặc phiên bản lạ, spawn không thuộc wave, spawn sai thứ tự, "đã xong" khi chưa ở wave cuối hoặc vẫn còn spawn chờ. `SeededRandom` không có hàm đặt lại tại chỗ nên tôi thay đối tượng bằng `SeededRandom.fromSnapshot` thay vì sửa `SeededRandom`.
- Test: 38 case. Mutation: 60 thay đổi. Lượt đầu bị treo (một thay đổi gây vòng lặp vô hạn), tôi phải dừng tiến trình và khôi phục file; sau khi thêm giới hạn thời gian cho mỗi lượt chạy: 49 bị bắt, 1 bị bắt do hết thời gian, 10 sống sót. Phân tích 10 cái đó: một điều kiện `min(target, waveEnd)` thật sự thừa (mọi spawn đều có thời điểm không vượt quá cuối wave) nên đã bỏ; một điều kiện `_finished ||` trong `nextWave` cũng thừa nên đã bỏ; còn lại là thiếu test (wave cuối không có jitter, hòa thời gian với hơn 32 mục, jitter bao gồm cả `jitterMs`, bộ ngẫu nhiên không bị tiêu thụ bởi mục jitter 0, `waveElapsedMs` khi kết thúc, nạp một bản lưu hỏng khi đang ở wave sau, tiếp tục đúng bộ ngẫu nhiên giữa wave). Đã bổ sung test, chạy lại riêng từng thay đổi, tất cả đều bị bắt.
- Giới hạn: lịch chỉ báo "tạo gì, khi nào"; không có thực thể, AI hay đếm kẻ địch còn sống (game tự quyết khi nào gọi `nextWave()`).

