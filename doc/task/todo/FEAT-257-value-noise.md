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

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Giá trị kỳ vọng tính độc lập (Python/tay), không sao chép thuật toán vào test.
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian và giết cả nhóm tiến trình; KHÔNG chạy đột biến gây vòng lặp vô hạn (ăn bộ nhớ); `git add` mã nguồn trước khi chạy; đột biến sống sót phải được giải thích (thiếu test, mã thừa, hay bị che bởi một kiểm tra khác), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Mọi biên trong Phạm vi có test; giá trị kỳ vọng tính độc lập với mã.
- [ ] Dữ liệu từ nguồn không tin cậy trả `SdkFailure` kiểu `validation`, không ném.
- [ ] Mọi kiểu công khai có dartdoc nêu rõ giới hạn và những gì KHÔNG hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/value_noise_test.dart`
