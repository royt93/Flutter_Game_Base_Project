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

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter).
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Chuỗi lạ hoặc quá lớn trả `SdkFailure`, không ném và không treo.
- [x] `min <= total <= max` với mọi lần tung (test thuộc tính).
- [x] Cùng seed cùng kết quả; `toString()` phân tích lại ra đúng biểu thức.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/dice_roller_test.dart`

## Kết quả thực hiện

- API: `DiceExpression({count, sides, modifier})`, `DiceExpression.parse(text)` trả `SdkResult`, `roll(Random)` trả `DiceRoll{rolls, modifier, total}`, `min`, `max`, `toString`, `==`. File `lib/core/utils/dice_roller.dart`.
- Giới hạn: tối đa 100 xúc xắc, 1000 mặt, modifier trong +/-10000, chuỗi tối đa 64 ký tự (kiểm trước mọi xử lý khác). Không hỗ trợ giữ cao nhất, nổ xúc xắc hay nhiều số hạng (`1d6+1d4`) - ghi trong dartdoc.
- Lỗi tìm thấy khi làm: `2d6 3` từng bị đọc thành `2d63` (đã chặn khoảng trắng giữa hai chữ số) và chuỗi rất dài vẫn bị xử lý (đã chặn ở 64 ký tự).
- Test: 25 case; `toString` đọc lại bằng `parse` ra biểu thức bằng nhau; phân bố 2d6 kiểm tra thống kê; cùng seed ra cùng kết quả.
- Mutation: đột biến sống sót cuối cùng: `hashCode` bỏ `modifier`. Đây là đột biến tương đương về hợp đồng (đối tượng bằng nhau vẫn có hash bằng nhau; chỉ thêm va chạm hash), nên không ép test; test hiện có đã kiểm bằng nhau thì hash bằng nhau.
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5104 test gốc xanh; `example` 511 xanh (một lần chạy đầu có 1 test lỗi không tái hiện, chạy lại xanh, chưa xác định test nào); API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đều đạt.
