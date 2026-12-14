---
id: FEAT-263
title: "Đường cong Bézier bậc 2/3: điểm theo t, độ dài xấp xỉ và điểm đều theo quãng đường"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-14 (sau 0.14.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

`CoinFlyOverlay`/`ItemFlyOverlay` bay theo đường riêng của chúng; không có kiểu đường cong thuần Dart dùng chung. Flutter có `Path.computeMetrics` nhưng cần `dart:ui` và không dùng được trong engine thuần Dart hay test headless.

## Rủi ro đã nêu

Trùng một phần với `Path.computeMetrics` của Flutter. Chỉ đáng làm nếu giữ thuần Dart (không `dart:ui`) và đủ nhỏ: bậc 2 và 3, không spline nhiều đoạn, không vẽ.

## Phạm vi đề xuất

- `QuadraticBezier(p0, p1, p2)` và `CubicBezier(p0, p1, p2, p3)` với điểm kiểu `(double x, double y)` hoặc kiểu nhỏ riêng; `pointAt(t)`, `tangentAt(t)`, `approxLength({segments})`, `pointAtDistance(d)` (đều theo quãng đường, qua bảng độ dài tích luỹ), `samples(count)`.
- `t` ngoài [0, 1] bị kẹp; điểm NaN/vô hạn là `ArgumentError` ở hàm dựng (hoặc `SdkFailure` nếu dựng từ dữ liệu ngoài); `segments` trong 1..1000.
- Test: đầu mút, trung điểm tính tay, đường thẳng suy biến cho độ dài đúng, độ dài hội tụ khi tăng `segments` (so với tích phân Simpson viết riêng), `pointAtDistance` đơn điệu và đúng đầu/cuối, tiếp tuyến chuẩn hoá, điểm trùng nhau không chia cho 0.

## Câu hỏi mở

Kiểu điểm. Đề xuất: record `(double, double)` để không thêm kiểu Vector (Flame đã có `Vector2`, game tự đổi).

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter, trừ khi ghi khác). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, tương đương, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [x] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [x] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/bezier_curve_test.dart`

## Kết quả thực hiện

- API (`lib/core/utils/bezier_curve.dart`, thuần Dart): `CurvePoint(x, y)` (cộng/trừ/nhân, length, equality), `QuadraticBezier(p0,p1,p2)` và `CubicBezier(p0,p1,p2,p3)` với `pointAt(t)` (kẹp t vào [0,1]), `tangentAt(t)`, `approxLength(segments=100)` (tổng dây cung), `pointAtDistance(distance, segments=100)` (bảng chiều dài tích luỹ + tìm nhị phân, gần đều theo quãng đường), `samples(count)` (đều theo t, gồm hai đầu mút).
- Tham số: segment 1..1000, sample 2..1001, control point hữu hạn và |x|/|y| <= 1e12 (chặn tràn tổng chiều dài); sai là `ArgumentError`; `distance` NaN là `ArgumentError`, âm / lớn hơn chiều dài (kể cả +/-infinity) kẹp về đầu/cuối. Không `dart:ui`; ở UI đổi sang `Offset`.
- Test: 20 case. Giá trị điểm/tangent tính tay tại t=0, .25, .5, .75, 1; độ dài 2 đường cong so với tích phân Simpson độc lập trên đạo hàm (Python: quadratic 14.789428575445926, cubic 20); số đoạn tăng thì hội tụ; đường thẳng bậc 2/3; pointAtDistance đầu/cuối, nửa quãng đường, đơn điệu; đường suy biến/trùng điểm; phép tịnh tiến (bắt hệ số p0 sai); biên và dữ liệu NaN/infinity.
- Mutation: 40 đột biến, trong đó 28 chạy đầu, 6 chạy lại sau khi bổ sung test p0/tịnh tiến, 6 lân cận nữa. 8 sống sót lần đầu: 2 thiếu test (sai hệ số p0, toạ độ âm/y không kiểm; đã thêm test và bắt), 5 tương đương/không đổi kết quả (clamp khoảng cách ở đầu/cuối, điều kiện `span == 0` vì mẫu trả cùng, điểm cube tie cho ra cùng ô hợp lệ), 1 điều kiện `isFinite` thừa do giới hạn độ lớn. Mutant NaN cho Quadratic không cô lập được bằng runner vì code cùng block được cả Quadratic/Cubic dùng; thêm test riêng quadratic/cubic, giữ guard. Một số neo cho `dart format` trượt (days/sample), chạy lại các neo đã đổi; mutant vòng lặp bị giới hạn, không có mutant treo.
- Giới hạn: chiều dài là xấp xỉ dây cung, không tích phân giải tích; `pointAtDistance` gần đều theo bảng hữu hạn nên tăng `segments` nếu cần chính xác hơn (tối đa 1000). Không spline nhiều đoạn.
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5469 test gốc xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Không đổi `example/`.
