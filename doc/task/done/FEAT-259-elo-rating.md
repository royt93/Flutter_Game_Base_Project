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

- `flutter test test/core/utils/elo_rating_test.dart`

## Kết quả thực hiện

- API (`lib/core/utils/elo_rating.dart`): `EloRating.expectedScore(a, b)` -> `SdkResult<double>`, `EloRating.update({ratingA, ratingB, scoreA, k = 32, floor})` -> `SdkResult<EloResult>`, `EloResult{ratingA, ratingB}`, hằng `minRating` 0, `maxRating` 10000, `minK` 1, `maxK` 100. Hạng là số nguyên.
- Dùng "Đề xuất": có tham số tuỳ chọn `floor` (mặc định không có). Làm tròn MỘT lần độ lệch (nửa làm tròn ra xa số 0) rồi cộng cho A và trừ cho B, nên tổng hai bên được bảo toàn đúng; làm tròn riêng từng bên sẽ lệch 1 điểm ở các ca `.5`. Chỉ giới hạn (khoảng 0..10000 hoặc `floor`) mới phá được sự bảo toàn, ghi trong dartdoc.
- Lỗi trong tài liệu do test bắt được, đã sửa: tôi viết "kỳ vọng nằm hẳn trong (0, 1)" nhưng với chênh lệch cỡ 9000 điểm số thực làm tròn thành đúng 1.0. Kết quả `update` vẫn đúng (thắng chắc thì không đổi điểm); dartdoc nay nói rõ và có test riêng.
- Test: 80 case. 9 giá trị kỳ vọng và 55 kết quả `update` (gồm ca có `floor`, ca chạm biên, ca `k` nhỏ) do một script Python độc lập tính, với làm tròn nửa ra xa số 0 viết tay (vì `round` của Python là làm tròn chẵn); các giá trị tính tay (1500 v 1500 thắng +16, 1700 v 1500 thắng/thua/hoà, kèo dưới thắng); hai bên đổi chỗ cho kết quả đối xứng; tổng được bảo toàn khi không chạm giới hạn; thắng không giảm điểm, thua không tăng điểm; bất ngờ thì được nhiều điểm hơn; `k` lớn thì dịch xa hơn; mọi đầu vào sai là `validation`, không ném.
- Mutation: 43 đột biến + 1 chạy lại. 2 sống sót lần đầu: `keep high` (thiếu test chạm đúng 10001, đã thêm và bắt được) và `r <= low` thay `r < low` (đột biến tương đương, trả cùng giá trị khi bằng nhau).
- Chưa làm: Glicko/TrueSkill, đội, hạng sàn theo bậc, lưu và ghép trận (ngoài phạm vi, game tự làm).
- Cổng cuối (2026-12-14): `flutter analyze` sạch; 5389 test gốc xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Không đổi `example/`.
