---
id: FEAT-248
title: "DailySeed: seed 'câu đố hôm nay' giống nhau trên mọi máy, từ ngày và một khoá game"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-13 (sau 0.12.0 và đợt FEAT-240..247), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `todayEpochDayClamped()` (ngày không bị tua đồng hồ lùi), `fnv1aHash` (băm ổn định mọi nền tảng), `SeededRandom`, `DailyQuestService`/`DailyLoginService` (đổi kỳ theo ngày). KHÔNG có hàm nào cho ra MỘT seed theo ngày dùng chung cho mọi người chơi (puzzle of the day, thử thách hằng ngày giống nhau trên mọi máy).

## Rủi ro đã nêu

Múi giờ: 'hôm nay' ở Hà Nội và California khác nhau; chọn UTC thì cả thế giới cùng đề nhưng đổi đề lúc 7 giờ sáng ở Việt Nam. Cũng dễ thành một hàm một dòng: nếu vậy chỉ ghi dartdoc và ví dụ, không thêm kiểu mới (báo owner).

## Phạm vi đề xuất

- `dailySeed({required String gameKey, required int epochDay, int salt = 0}) -> int` thuần Dart: `fnv1aHash('$gameKey:$epochDay:$salt')` mở rộng đủ 32 bit, bất biến qua nền tảng và phiên bản.
- Tiện ích `SeededRandom dailyRandom(gameKey, epochDay)` và `int epochDayUtc(DateTime)` (UTC, không đọc đồng hồ thật; người gọi đưa vào).
- Test: cùng khoá + ngày cho cùng seed (kèm vài giá trị CỐ ĐỊNH ghi cứng để bắt thay đổi thuật toán làm lệch puzzle giữa các bản), khác ngày/khoá/salt cho seed khác, ngày âm và rất lớn, khoá rỗng là `ArgumentError`, `epochDayUtc` đúng quanh nửa đêm UTC và năm nhuận.

## Câu hỏi mở

Múi giờ: UTC (đề xuất) hay giờ máy. Đề xuất UTC cho 'cùng đề cho mọi người'; app muốn theo giờ địa phương tự đưa `epochDay` vào.

## Các bước (mỗi bước một commit, tick khi xong)

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Giá trị seed mẫu phải được ghi cứng trong test (golden value).
- [ ] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [ ] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [ ] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [ ] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Seed ổn định: vài cặp (khoá, ngày) -> số cố định ghi cứng trong test.
- [ ] Khoá rỗng hoặc salt âm bị từ chối bằng `ArgumentError`.
- [ ] Dartdoc nêu rõ múi giờ và cách đổi.
- [ ] Nếu chỉ là một hàm một dòng thì task đóng với ví dụ trong dartdoc (kết luận hợp lệ).

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/daily_seed_test.dart`
