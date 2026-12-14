---
id: FEAT-259
title: "EloRating: tính điểm xếp hạng sau trận (kỳ vọng thắng, hệ số K, hạng mới)"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-14 (sau đợt FEAT-248..255), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `LocalScoreboardService` (bảng điểm cục bộ), `LeaderboardList`/`PodiumWidget` (hiển thị) và `TieredLeaderboardRow`. KHÔNG có phép tính xếp hạng theo đối thủ; game PvP bất đồng bộ phải tự viết và dễ sai làm tròn.

## Rủi ro đã nêu

Chỉ là phép tính: không ghép trận, không mạng, không lưu. Dễ hứa quá (Glicko, TrueSkill, đội); chỉ làm Elo hai bên, hoà được tính 0,5. Làm tròn và hệ số K phải rõ ràng vì game khác nhau chọn khác nhau.

## Phạm vi đề xuất

- `EloRating.expectedScore(ratingA, ratingB)` -> số thực trong (0, 1) theo công thức chuẩn thang 400.
- `EloRating.update({ratingA, ratingB, scoreA /*1, 0.5, 0*/, k = 32})` -> `SdkResult<EloResult>` với hạng mới của hai bên, tổng điểm hai bên được bảo toàn trước khi làm tròn; làm tròn gần nhất (nửa lên) ra số nguyên và ghi rõ.
- Giới hạn hạng (ví dụ 0..10000) và K (1..100); NaN, vô hạn, `scoreA` khác 0/0,5/1 là `validation`.
- Test: giá trị tính tay (1500 vs 1500 thắng 16 điểm với K=32, 1700 vs 1500 và ngược lại), hoà, đối xứng (A thắng B là B thua A cùng số điểm), bảo toàn tổng, biên, và đối chiếu bản tính độc lập trên nhiều cặp ngẫu nhiên.

## Câu hỏi mở

Cho hạng sàn (không xuống dưới một mức). Đề xuất: có tham số tuỳ chọn `floor` mặc định không có, vì nhiều game cần.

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

- `flutter test test/core/utils/elo_rating_test.dart`
