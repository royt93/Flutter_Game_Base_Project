---
id: FEAT-243
title: "StarThresholds: đổi điểm (hoặc số nước đi, thời gian) ra 1-3 sao theo ngưỡng, kiểm tra ngưỡng hợp lệ"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-08 (sau đợt 0.12.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Grep trong `lib`: có widget hiển thị `StarRating` và `ProgressBarStars`, `LevelSelectGrid` nhận sao đã tính sẵn, nhưng KHÔNG có hàm đổi kết quả màn chơi ra số sao. Mỗi game tự viết `if score >= a`.

## Rủi ro đã nêu

Rất nhỏ. Có thể chỉ là một hàm trong tiện ích có sẵn; nếu thấy không đáng một kiểu riêng thì gộp vào `economy_math.dart` và báo owner thay vì tạo file mới. Không đưa luật chấm điểm vào (game quyết định điểm là gì).

## Phạm vi đề xuất

- `StarThresholds({required List<num> thresholds, bool lowerIsBetter = false})` thuần Dart: `starsFor(num value) -> int` (0..thresholds.length), kiểm tra lúc dựng: ngưỡng không rỗng (tối đa 5), tăng dần chặt (hoặc giảm dần chặt khi `lowerIsBetter`, dùng cho số nước đi hoặc thời gian), không NaN.
- `nextThreshold(value)` để HUD hiển thị 'còn bao nhiêu để được sao tiếp'; `fromJson` an toàn cho bảng ngưỡng từ remote config (`SdkResult`, không ném).
- Test biên: đúng bằng ngưỡng (đạt), dưới ngưỡng đầu (0 sao), vượt ngưỡng cuối, `lowerIsBetter`, ngưỡng không tăng chặt bị từ chối.

## Câu hỏi mở

Đạt ngưỡng khi `>=` (hay `>` ). Đề xuất `>=` (đúng bằng ngưỡng thì được sao); với `lowerIsBetter` thì `<=`.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter).
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check, chạy từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn), baseline phải xanh trước; đột biến sống sót phải được giải thích (thiếu test hay mã thừa).
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai (`tool/dartdoc_coverage_check.dart`).
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Bảng ngưỡng sai (rỗng, không đơn điệu chặt, NaN) bị từ chối lúc dựng.
- [x] Đúng bằng ngưỡng được sao, kể cả khi `lowerIsBetter`.
- [x] `fromJson` từ dữ liệu hỏng trả `SdkFailure`, không ném.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/star_thresholds_test.dart`

## Kết quả thực hiện

- API: `StarThresholds({thresholds, lowerIsBetter = false})`, `starsFor(value)`, `nextThreshold(value)`, `maxStars`, `toJson()`, `fromJson(untrusted) -> SdkResult<StarThresholds>`. Dùng "Đề xuất": đạt ngưỡng khi `>=` (hoặc `<=` với `lowerIsBetter`), tức đúng bằng ngưỡng thì được sao. Tôi tạo lớp riêng (`star_thresholds.dart`) vì `economy_math.dart` là công thức kinh tế, không hợp để nhét thêm.
- Ràng buộc lúc dựng (`ArgumentError`): 1-5 ngưỡng, hữu hạn, tăng chặt (giảm chặt khi `lowerIsBetter`). `fromJson` không ném lỗi.
- Test: 18 case. Mutation: 26 đột biến, 3 sống sót ở lượt đầu: kiểm NaN trong `starsFor` là thừa (mọi so sánh với NaN đều sai) nên đã bỏ dòng đó và ghi trong dartdoc; kiểm NaN trong constructor chỉ lộ ra với bảng một phần tử (so sánh thứ tự không chạy) nên thêm test; sau đó các đột biến đều bị bắt.

