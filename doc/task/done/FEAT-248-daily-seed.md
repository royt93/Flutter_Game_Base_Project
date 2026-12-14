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

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Giá trị seed mẫu phải được ghi cứng trong test (golden value).
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check: baseline xanh trước, từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn); đột biến sống sót phải được giải thích (thiếu test hay mã thừa), ghi vào kết quả.
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai.
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Seed ổn định: vài cặp (khoá, ngày) -> số cố định ghi cứng trong test.
- [x] Khoá rỗng hoặc salt âm bị từ chối bằng `ArgumentError`.
- [x] Dartdoc nêu rõ múi giờ và cách đổi.
- [x] Nếu chỉ là một hàm một dòng thì task đóng với ví dụ trong dartdoc (kết luận hợp lệ).

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/daily_seed_test.dart`

## Kết quả thực hiện

- API: `dailySeed({gameKey, epochDay, salt = 0}) -> int`, `dailyRandom(...) -> SeededRandom`, `epochDayUtc(DateTime) -> int`, trong `lib/core/utils/daily_seed.dart`. Dùng "Đề xuất" của task: múi giờ là UTC (cùng đề cho mọi người, đổi đề lúc 07:00 ở Việt Nam, 16:00 ở bờ Tây Mỹ); ai muốn theo nửa đêm địa phương tự đưa số ngày vào (dartdoc nói rõ đánh đổi).
- Khi đọc code tôi thấy kit ĐÃ dùng ngày UTC (`todayEpochDayClamped`) và đã có `SeededChallengeService` (seed theo đồng hồ + bảng điểm + replay). Hàm mới không thay thế nó, chỉ là hàm thuần không có dịch vụ nào đi kèm; dartdoc ghi mối quan hệ này. Đây là lý do task có thể "chỉ là một hàm": giá trị thật nằm ở (1) thuật toán được đóng băng và có giá trị cố định, (2) `epochDayUtc` làm tròn xuống đúng cho ngày âm, (3) kiểm tra đầu vào.
- Thuật toán: FNV-1a 32-bit trên `'$gameKey:$epochDay:$salt'`. Hai trường cuối luôn là số nên mã hoá không mập mờ dù khoá có dấu `:` (có test). Khoá rỗng hoặc salt âm là `ArgumentError`.
- Test: 26 case, gồm 9 giá trị cố định do một chương trình Python độc lập (không dùng mã của tôi) tính ra; 3650 ngày liên tiếp cho 3650 seed khác nhau với hai khoá; `epochDayUtc` đối chiếu với `datetime` của Python (kể cả 29/2/2024, 1969, 1900, quanh nửa đêm UTC).
- Mutation: 15 đột biến, 1 sống sót ở lượt đầu: `toUtc()` thừa vì `millisecondsSinceEpoch` là cùng một thời điểm dù `DateTime` là giờ địa phương hay UTC. Đã bỏ `toUtc()` và sửa dartdoc; chạy lại đột biến liên quan: bị bắt.
- Tôi từng thêm một hàm `pickForDay` ngoài phạm vi task rồi gỡ ngay trước khi commit.
- Giới hạn: hai ngày khác nhau về lý thuyết có thể trùng seed 32 bit (không xảy ra với 10 năm cho hai khoá thử, có test).

