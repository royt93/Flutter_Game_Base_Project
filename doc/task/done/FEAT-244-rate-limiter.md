---
id: FEAT-244
title: "RateLimiter: token bucket điều khiển bằng thời gian do game đưa vào (chặn spam mua, gửi, xem quảng cáo)"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-08 (sau đợt 0.12.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `throttled(callback, window)` (bỏ lần gọi trong cửa sổ sau lần đầu), `AsyncActionGuard` (bỏ lần gọi khi lần trước chưa xong), `RetryPolicy`, `PersistentCooldownService` (hồi chiêu một hành động, lưu bền). KHÔNG có giới hạn 'tối đa N lần trong T giây có cho phép bùng nổ' (token bucket).

## Rủi ro đã nêu

Dễ trùng với `throttled` và `PersistentCooldownService`. Task chỉ đáng làm nếu có nhu cầu thật cho hạn mức nhiều lần (ví dụ 5 lần mua thử trong 10 giây) mà hai cái kia không đáp ứng; bước 1 phải ghi bảng so sánh ba công cụ và dừng báo owner nếu `throttled` đủ dùng.

## Phạm vi đề xuất

- `RateLimiter({required int capacity, required int refillEveryMs, int refillAmount = 1})`: `tryAcquire(nowMs, {int cost = 1}) -> bool`, `retryAfterMs(nowMs)`, `tokens(nowMs)`; trạng thái tính lười từ thời gian đưa vào (không Timer), thời gian đi lùi là `ArgumentError`; `toJson/restore` (`SdkResult`).
- Test: bùng nổ đến `capacity` rồi bị chặn, hồi đủ token sau `refillEveryMs`, không vượt `capacity`, `cost > capacity` là `ArgumentError`, bước thời gian khổng lồ không tràn số, lưu giữa chừng rồi tiếp tục.

## Câu hỏi mở

Có cần phiên bản bền (lưu qua `StorageService`) hay chỉ trong bộ nhớ. Đề xuất: chỉ trong bộ nhớ + `toJson`, để game tự lưu nếu cần (đồng bộ với các tiện ích thuần Dart khác).

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. (đã so sánh, xem Kết quả thực hiện; API chưa chốt vì chờ quyết định của owner) Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [-] KHÔNG LÀM (task đóng theo quyết định của owner): 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter). Bước 1 phải gồm bảng so sánh với `throttled`, `AsyncActionGuard`, `PersistentCooldownService`.
- [-] KHÔNG LÀM (task đóng theo quyết định của owner): 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [-] KHÔNG LÀM (task đóng theo quyết định của owner): 4. Mutation check, chạy từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn), baseline phải xanh trước; đột biến sống sót phải được giải thích (thiếu test hay mã thừa).
- [-] KHÔNG LÀM (task đóng theo quyết định của owner): 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai (`tool/dartdoc_coverage_check.dart`).
- [-] KHÔNG LÀM (task đóng theo quyết định của owner): 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [-] KHÔNG LÀM (task đóng theo quyết định của owner): Bảng so sánh ba công cụ có sẵn được ghi; nếu không có nhu cầu thật thì task đóng với kết luận 'không làm' (hợp lệ).
- [-] KHÔNG LÀM (task đóng theo quyết định của owner): Token không bao giờ vượt `capacity` hay âm, với mọi chuỗi gọi (test ngẫu nhiên có seed).
- [-] KHÔNG LÀM (task đóng theo quyết định của owner): Thời gian đi lùi và `cost` sai là `ArgumentError`.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/rate_limiter_test.dart`

## Kết quả thực hiện

### Bước 1: so sánh với công cụ có sẵn (2026-12-13)

| Nhu cầu | `throttled` | `AsyncActionGuard` | `PersistentCooldownService` | token bucket (task này) |
|---|---|---|---|---|
| Chống bấm đúp (bỏ lần gọi trong cửa sổ ngắn) | có | có (trong lúc lần trước chưa xong) | không | thừa |
| Một lần dùng rồi phải chờ N giây, lưu qua lần tắt app | không (chỉ trong bộ nhớ) | không | có (chống tua đồng hồ) | không |
| Cho dùng K lần nhanh liên tiếp, rồi hồi dần | KHÔNG | KHÔNG | KHÔNG (mỗi khoá một cooldown) | có |
| Tối đa N lần trong T giây | không | không | không | có |

- Khoảng trống thật chỉ có một dòng: "bùng nổ có hạn mức rồi hồi dần".
- Người dùng trong kit hiện tại: không có. Chỉ `PrivacyAwareAnalyticsSampler._allowByRateLimit` có một bộ giới hạn cửa sổ cố định, và nó là hàm riêng tư cho sự kiện phân tích, không dùng lại được. Không có màn hình hay dịch vụ nào của kit (mua, xem quảng cáo, gửi góp ý) cần hạn mức bùng nổ; các thao tác đó đã dùng `throttled`, `AsyncActionGuard` hoặc cooldown.
- Đề xuất của Claude: KHÔNG làm cho tới khi có một nhu cầu cụ thể (đúng tinh thần bước 1 của task: dừng báo owner nếu cái có sẵn đủ dùng). Nếu sau này có, kiểu `RateLimiter` đã được phác thảo đầy đủ ở "Phạm vi đề xuất" và sẽ tốn cỡ S.
- Trạng thái: ĐÓNG, KHÔNG LÀM. Owner chọn "Đóng, không làm" (2026-12-13). Không có mã, test hay export nào được thêm. Mở lại khi có một nhu cầu cụ thể về hạn mức bùng nổ có hồi dần; thiết kế đã phác thảo ở "Phạm vi đề xuất".
