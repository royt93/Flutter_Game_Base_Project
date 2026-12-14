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

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter, trừ khi ghi khác). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, tương đương, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [ ] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [ ] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/bezier_curve_test.dart`
