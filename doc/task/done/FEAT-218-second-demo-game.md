---
id: FEAT-218
title: "Demo game thứ hai rất nhỏ trong example (endless runner hoặc merge) để thử kit ở thể loại khác Match-3"
type: feature
layer: example
priority: P4
effort: M
source: "Đề xuất của Claude 2026-11-23, owner chọn đưa vào backlog (đề xuất đã nêu là rủi ro phạm vi)"
---

Hiện kit chỉ được chứng minh qua Match-3 Lite, Classic Flame và Sprite Arena. Một game thứ hai khác thể loại sẽ lộ lỗ hổng API sớm (vd thiếu FSM/pathfinding/undo ở FEAT-215/216/217).

## Rủi ro đã nêu

Lệch trọng tâm: owner đã nói demo chỉ cần "sơ sơ", trọng tâm là SDK/widget/helper. Làm SAU FEAT-215/216/217 và chỉ khi một trong số đó cần demo.

## Phạm vi đề xuất

Một màn hình + một engine nhỏ thuần Dart (không Flame, để dùng lại pattern Match-3 và test nhanh), nối GameSessionController/PauseOverlay/EconomyWallet như Match-3. Có test widget + engine; không cần test thiết bị mới ngoài một lượt tay.

## Câu hỏi mở

Thể loại: merge (dùng Grid của FEAT-215) hay endless runner (cần Flame). Đề xuất merge.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. CHỈ bắt đầu sau FEAT-215/216/217 và khi một trong số đó cần demo; xác nhận lại với owner (đã nói demo sơ sơ).
- [x] 2. Chốt thể loại (đề xuất: merge, dùng `Grid` của FEAT-215) và ghi phạm vi tối thiểu trong "Kết quả thực hiện".
- [x] 3. Engine thuần Dart + test (cùng cách `Match3Engine`), không Flame ở bản đầu.
- [x] 4. Màn hình trong `example/lib/screens/`: nối `GameSessionController`, `PauseOverlay`, `EconomyWallet`; thêm lối vào từ `mini_game_hub_screen.dart`.
- [x] 5. Test widget màn hình (`pump` có thời hạn vì `NeonBg`); một lượt chạy tay trên S24U hoặc ghi rõ chưa chạy.
- [x] 6. Cập nhật `example/README.md` (bản đồ điều hướng) và cổng cuối example: `cd example && flutter analyze && flutter test --exclude-tags slow`; chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Chơi được một vòng (bắt đầu, thắng/thua, lưu).
- [x] Không thêm API công khai vào package trừ khi một task khác đã chốt.

## Lệnh kiểm chứng nhanh

- `cd example && flutter test`

## Kết quả thực hiện

- Quyết định của owner (AskUserQuestion 2026-12-14): làm game **merge trên Grid** (tên **Merge Slide**), engine thuần Dart, không Flame. Điều kiện "chỉ làm sau FEAT-215/216/217 và khi cần demo" đã thoả: dùng `Grid`, `UndoStack` và `SwipeDirection`; owner đã chọn rõ thể loại nên coi là đã xác nhận.
- File: `example/lib/game/merge_slide_engine.dart` (luật chơi), `example/lib/screens/merge_slide_screen.dart` (màn hình), lối vào trong `mini_game_hub_screen.dart`, 11 khoá dịch `merge_*`/`mini_game_merge` thêm vào CẢ 7 ngôn ngữ (es/pt/id/th/ja do máy viết, chưa có người bản ngữ xem). KHÔNG thêm API vào package.
- Engine: bàn 2..8 (mặc định 4x4), mỗi nước trượt gộp mọi ô, ô bằng nhau gộp một lần mỗi nước, sinh ô 2 (hoặc 4 với xác suất 1/10), thắng khi đạt `target` (luỹ thừa của 2 từ 8 đến 2^20, mặc định 2048), thua khi hết ô trống và hết cặp kề bằng nhau. Hoàn tác (`UndoStack`, giữ 50 bước) khôi phục bàn, điểm và số nước, kể cả sau khi game kết thúc (không khôi phục ô ngẫu nhiên). `toJson`/`restore`: `restore` kiểm tra dữ liệu không tin cậy (kích thước, độ dài, ô phải là 0 hoặc luỹ thừa của 2, điểm/nước không âm), tự dựng lại trạng thái từ bàn chứ không tin trạng thái đã lưu, không ném và không đổi gì khi lỗi; lịch sử hoàn tác không lưu.
- Màn hình nối: `GameSessionController` (+`PauseOverlay`), `EconomyWallet` (thưởng 25 xu khi thắng, mã giao dịch theo lượt chơi nên hoàn tác rồi thắng lại không trả hai lần), `LocalScoreboardService`, `VersionedJsonStore` (lưu sau mỗi nước, đọc lại có kiểm tra), vuốt (`SwipeDirectionDetector`) HOẶC bốn nút mũi tên có nhãn cho trình đọc màn hình, Hoàn tác, Ván mới, Tạm dừng.
- Lỗi thật tìm thấy bằng test màn hình/đột biến, đã sửa: (1) ván kết thúc ngay ở nước đầu thì `win()`/`lose()` bị máy trạng thái từ chối vì phiên còn `ready`, nên phiên không bao giờ sang `won`/`lost` (nay bắt đầu phiên trước); (2) màn hình không biết khi phiên đổi trạng thái từ menu tạm dừng/hệ thống, nên các nút không xám/sáng lại đúng lúc (nay nghe `session.snapshot`); (3) `restore` chấp nhận ô là `-2^63` vì `c & (c - 1)` tràn số (nay kiểm dấu trước); (4) `dart format lib/screens` định dạng nhầm ba màn hình không liên quan, đã khôi phục trước khi commit.
- Test: engine 23 case (tham chiếu đệ quy viết riêng cho việc trượt và trạng thái thắng/thua trên 600 bàn ngẫu nhiên, mọi hướng, kích thước 2..8; các nước tính tay; hoàn tác từng bước; lưu/đọc và 19 kiểu lưu hỏng) và màn hình 29 case (một vòng chơi: bắt đầu, vuốt và nút, thắng, thua, lưu và đọc lại, hoàn tác, ván mới, thưởng xu đúng một lần kể cả sau hoàn tác và qua hai lượt chơi, phiên chơi đúng ở mọi bước, tạm dừng làm tắt/bật nút, Restart trong menu tạm dừng, lưu hỏng, nhãn trình đọc màn hình, màn hình ngang 568x320 ở chữ 1.0x và 2.0x, vào từ hub).
- Mutation: engine 52 đột biến + 2 chạy lại; màn hình 50 đột biến ở lần đầu (26 sống sót), sau khi đơn giản hoá và bổ sung test chạy lại 42 đột biến, còn 1 sống sót. Phân loại 26 ban đầu: mã THỪA đã xoá (cờ `_rewarded` vì ví đã chống trả trùng; ba lớp chặn "đang tạm dừng" chồng nhau vì lớp phủ tạm dừng đã chặn chạm; bước kiểm phiên trước khi tạm dừng vì máy trạng thái đã từ chối), phần còn lại là THIẾU TEST (runId, hạng thua, hoàn tác sau thắng, Restart từ menu, nhãn trình đọc, nút tắt khi tạm dừng), đã bổ sung. Còn sống sót: huỷ `Worker` nghe phiên trong `dispose()` (dọn tài nguyên, không quan sát được vì `mounted` đã chặn mọi hiệu ứng). Ở engine còn 1 đột biến tương đương (`c < -1` thay `c < 0` ở kiểm dấu thì vẫn bị bắt bởi test số nguyên nhỏ nhất; mutant yếu `c < -1` sống sót vì giá trị -1 vốn đã bị loại bởi kiểm luỹ thừa của 2).
- Smoke test trên máy thật (TECNO KJ7, Android 14, 2026-12-14, bản debug): chơi được vuốt và nút mũi tên, gộp ô đúng luật, Hoàn tác, Tạm dừng (chặn vuốt khi đang dừng), tắt hẳn rồi mở lại vẫn khôi phục đúng bàn, điểm, số ván, kỷ lục; không có dòng lỗi nào trong nhật ký; nhãn tiếng Thái hiển thị đúng. Sự kiện chạm được bơm qua adb (chưa phải ngón tay người). Bằng chứng: `myKeyStore/com.galaxyjoy.roycasualkit/evidence/FEAT-218-mergeslide-tecno-2026-12-14/`.
- Chưa làm: chơi tới lúc thắng/thua trên máy, xác nhận tự tạm dừng khi xuống nền (chỉ thấy quay lại bình thường, không có bằng chứng từ nhật ký), TalkBack (HOÃN theo owner 2026-12-08), golden của màn hình, không có hiệu ứng trượt/gộp hoạt hoạ (ô đổi tức thì, chỉ làm mờ màu bằng `AnimatedContainer`). Không có `example/integration_test` cho game này.
- Cổng cuối (2026-12-14): `flutter analyze` gốc và example sạch; 5389 test gốc xanh; 565 test example xanh; API check, dartdoc, accessibility, SBOM, asset license, performance budget, deprecation đạt. Chạy lại bộ example sau khi sửa không phát hiện test nào đỏ.
