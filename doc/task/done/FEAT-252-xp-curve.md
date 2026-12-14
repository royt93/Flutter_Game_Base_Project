---
id: FEAT-252
title: "XpCurve: bộ sinh bảng cấp độ từ công thức (tuyến tính, mũ, chặn trên) cho PlayerProgressionService"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-13 (sau 0.12.0 và đợt FEAT-240..247), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

`PlayerProgressionService` nhận `List<LevelDefinition>` viết tay và có `validateLevelCurve`/`levelForTotalXp`/`xpIntoLevelForTotalXp`. KHÔNG có bộ sinh bảng từ công thức: game phải gõ tay hoặc tự viết vòng lặp rồi đoán có hợp lệ không.

## Rủi ro đã nêu

Nhiều game đã có công thức riêng; chỉ đáng làm nếu bao phủ vài dạng phổ biến và kết quả luôn qua `validateLevelCurve`. Không được lệch với quy tắc của nó (cấp cuối `xpToNext == 0`, các cấp khác > 0).

## Phạm vi đề xuất

- `XpCurve.linear/exponential/fromSteps` trả `SdkResult<List<LevelDefinition>>`: tham số (số cấp, XP cấp 1, hệ số tăng) kiểm hợp lệ, làm tròn rõ ràng, chặn tràn số nguyên (`xpToNext` có giới hạn trên), cấp cuối `xpToNext == 0`.
- Mọi bảng sinh ra PHẢI qua `validateLevelCurve` (test thuộc tính trên nhiều tham số).
- Test: số cấp 1 và 2, hệ số 1 (phẳng), hệ số lớn gây tràn bị từ chối chứ không bọc vòng, làm tròn lên hay xuống nhất quán, bảng ngắn khớp giá trị tính tay.

## Câu hỏi mở

Làm tròn: lên, xuống hay gần nhất. Đề xuất: gần nhất, tối thiểu 1 để không sinh `xpToNext == 0` ở giữa.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter).
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Mọi bảng sinh ra đều qua `validateLevelCurve` với tham số hợp lệ.
- [x] Tham số gây tràn hoặc không hợp lệ trả `SdkFailure`, không ném và không bọc vòng số.
- [x] Ví dụ trong dartdoc chạy được và được test.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/xp_curve_test.dart test/core/player_progression_service_test.dart`

## Kết quả thực hiện

- API: `XpCurve.linear`, `XpCurve.exponential`, `XpCurve.fromSteps`, `XpCurve.maxLevels = 10000`, trong `lib/core/xp_curve.dart` (không phải `utils/` vì phụ thuộc `LevelDefinition` của `PlayerProgressionService`). Mỗi hàm trả `SdkResult<List<LevelDefinition>>`; `levels` tính cả cấp tối đa cuối cùng (xpToNext = 0). Tuỳ chọn `maxXpPerLevel` chặn chi phí mỗi cấp.
- Dùng "Đề xuất": làm tròn gần nhất (nửa làm tròn lên), tối thiểu 1 (vì `baseXp >= 1` và `growth >= 1` nên không bao giờ ra 0 ở giữa). Ví dụ dartdoc `exponential(levels: 5, baseXp: 100, growth: 1.5)` ra 100, 150, 225, 338 và có test.
- Mọi bảng trả về đều đã qua `validateLevelCurve` (kiểm bên trong, và một test thuộc tính chạy 8000 lần tham số ngẫu nhiên: thành công thì hợp lệ và đúng số cấp, tham số sai thì `SdkFailure`, không bao giờ ném). Tràn số được từ chối chứ không bọc vòng, kể cả tổng tích luỹ (biên đúng: `levels: 32, baseXp: 1, growth: 2` vừa đủ 2^31-1, thêm một cấp thì bị từ chối).
- Test: 27 case, giá trị kỳ vọng do Python tính độc lập. Mutation: 38 đột biến chạy, 4 sống sót đều là đột biến tương đương hoặc mã thừa, đã giải quyết: `>=` so với `>` ở phép chặn (khi bằng nhau cho cùng giá trị; còn lại sau khi đơn giản hoá), bản sao danh sách trong `fromSteps` (thừa, đã bỏ), và biên `rounded >= _maxCost` (thiếu test, đã thêm test chi phí đúng bằng giới hạn). Một lỗ hổng thật được phát hiện nhờ phân tích: `maxXpPerLevel` lớn hơn giới hạn không bị kiểm tra, nay bị từ chối.
- Giới hạn: không có đường cong dạng bậc thang hay S; `fromSteps` dành cho các dạng khác.

