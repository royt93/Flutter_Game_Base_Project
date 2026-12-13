---
id: FEAT-255
title: "DiceRoller: phân tích '2d6+3' an toàn và tung xúc xắc có seed, trả từng viên và tổng"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-13 (sau 0.12.0 và đợt FEAT-240..247), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Quét `lib`: không có xúc xắc. `SeededRandom` và `weightedRandomPick` có sẵn nhưng chưa có kiểu ghi 'NdM+K' quen thuộc của board game/RPG.

## Rủi ro đã nêu

Nhỏ và dễ phình (giữ cao nhất, nổ xúc xắc, so sánh). Chỉ làm cú pháp cơ bản `NdM`, `+/-K`, và một giới hạn trên cứng cho N và M để chuỗi từ nguồn ngoài không treo máy.

## Phạm vi đề xuất

- `DiceExpression.parse(String) -> SdkResult<DiceExpression>` (không ném): `2d6+3`, `d20`, `1d8-1`, khoảng trắng, chữ hoa/thường; giới hạn `N <= 100`, `M <= 1000`, `|K| <= 10000`.
- `roll(Random) -> DiceRoll` (từng viên `rolls`, `modifier`, `total`), `min`, `max`, `toString()` chuẩn hoá để lưu; cùng seed cùng kết quả; phân bố đều (kiểm bằng đếm trên nhiều lần tung).
- Test: cú pháp đúng/sai (rỗng, `d0`, `0d6`, `2d`, `d`, số âm, ký tự lạ, rất lớn), giới hạn đúng ở biên, `min/max` đúng, phân bố xấp xỉ đều trên 6000 lần tung, cùng seed cùng chuỗi.

## Câu hỏi mở

Có hỗ trợ 'giữ cao nhất' (`4d6kh3`). Đề xuất: không ở bản đầu, thêm khi có nhu cầu.

## Các bước (mỗi bước một commit, tick khi xong)

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter).
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Chuỗi lạ hoặc quá lớn trả `SdkFailure`, không ném và không treo.
- [ ] `min <= total <= max` với mọi lần tung (test thuộc tính).
- [ ] Cùng seed cùng kết quả; `toString()` phân tích lại ra đúng biểu thức.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/dice_roller_test.dart`
