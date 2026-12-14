---
id: FEAT-257
title: "ValueNoise: nhiễu 1D/2D mượt có seed, để sinh địa hình, gió lắc, biến thể gạch"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-14 (sau đợt FEAT-248..255), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `SeededRandom` (luồng ngẫu nhiên lặp lại được), `generateMaze`, `weightedRandomPick`. KHÔNG có nhiễu mượt (giá trị gần nhau cho kết quả gần nhau) nên game phải tự viết.

## Rủi ro đã nêu

Nhiễu Perlin/simplex đủ bộ rất lớn. Chỉ làm value noise nội suy (có làm mượt smoothstep) và cộng nhiều tầng (fBm) vì đủ cho đa số game casual; ghi rõ KHÔNG phải Perlin chuẩn và không hứa khớp với thư viện khác.

## Phạm vi đề xuất

- `ValueNoise({required int seed})`: `noise1(x)` và `noise2(x, y)` trả số thực trong [0, 1], liên tục, cùng seed cho cùng kết quả trên mọi nền tảng (băm số nguyên bằng `fnv1aHash`, không dùng `dart:math` Random để không phụ thuộc phiên bản).
- `fractal2(x, y, {octaves, persistence, lacunarity})` cộng nhiều tầng, chuẩn hoá về [0, 1]; giới hạn `octaves` (1..8).
- Toạ độ NaN, vô hạn hay quá lớn gây tràn số nguyên là `SdkFailure` kiểu `validation` (hoặc `ArgumentError` cho tham số dựng), không ném từ dữ liệu ngoài.
- Test: giá trị cố định (tính độc lập bằng Python) cho vài toạ độ và seed, luôn trong [0, 1], liên tục (hai điểm rất gần cho giá trị gần), tại điểm nguyên bằng giá trị lưới, seed khác cho khác, tần số/độ cao âm và số 0, và so với bản vét cạn ở nhiều toạ độ ngẫu nhiên.

## Câu hỏi mở

Phạm vi toạ độ cho phép. Đề xuất: |x| và |y| dưới 2^24 để phần nguyên còn chính xác khi đổi sang số nguyên, ngoài đó là `validation`.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [x] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [x] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/value_noise_test.dart`

## Kết quả thực hiện

- API (`lib/core/utils/value_noise.dart`): `const ValueNoise({required int seed})` với `noise1(x)`, `noise2(x, y)`, `fractal2(x, y, {octaves = 4, persistence = 0.5, lacunarity = 2})`, hằng `maxCoordinate` (2^24) và `maxOctaves` (8). Trả `SdkResult<double>` trong `[0, 1)`.
- Dùng "Đề xuất": toạ độ có kích thước từ 2^24 trở lên, NaN hoặc vô hạn là `SdkFailure` kiểu `validation`; tham số `octaves`/`persistence`/`lacunarity` sai là `ArgumentError` (lỗi lập trình, được kiểm trước toạ độ). Băm số nguyên 32 bit riêng (kiểu lowbias32, nhân modulo 2^32 bằng mặt nạ) thay vì `dart:math` Random để kết quả không đổi theo phiên bản Dart. KHÔNG phải Perlin/simplex, ghi rõ trong dartdoc.
- Phát hiện khi tính giá trị mẫu: với seed 0 ô lưới (0,0) băm ra đúng 0 (điểm bất động của hàm băm), nên nhiễu ở gốc luôn 0; đã cộng một hằng số vào đầu vào băm và có test riêng cho seed 0.
- Giới hạn đã biết: các lớp mịn hơn của `fractal2` nhân toạ độ lên tới 2^45; phần nguyên vẫn đúng nhưng phần lẻ thô hơn nên hình sẽ khối hơn ở toạ độ cực lớn với `lacunarity` lớn (ghi trong mã). Chưa kiểm trên trình duyệt (chỉ Android/iOS).
- Test: 57 case. 44 giá trị cố định (nhiễu 1D, 2D, fractal mặc định và tuỳ chỉnh, 4 seed gồm 0 và âm) do một bản cài đặt Python độc lập tính ra, sai số 1e-12; trong [0, 1) trên 7 seed lạ và điểm xa; cùng seed cùng số, khác seed khác số; liên tục (kể cả quanh 0); giữa hai điểm lưới là trung điểm; trung bình xấp xỉ 0,5; biên 2^24; biên tham số.
- Mutation: 52 đột biến, 0 sống sót cuối cùng. Một đột biến sống sót lần đầu là mã thừa (`isFinite`, vì NaN và vô hạn đã không qua phép so sánh `abs() < 2^24`); đã xoá và chạy lại hai đột biến liên quan, đều bị bắt.
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5292 test gốc xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Không đổi `example/`.
