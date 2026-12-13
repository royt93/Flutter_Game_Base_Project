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

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter).
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Mọi bảng sinh ra đều qua `validateLevelCurve` với tham số hợp lệ.
- [ ] Tham số gây tràn hoặc không hợp lệ trả `SdkFailure`, không ném và không bọc vòng số.
- [ ] Ví dụ trong dartdoc chạy được và được test.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/xp_curve_test.dart test/core/player_progression_service_test.dart`
