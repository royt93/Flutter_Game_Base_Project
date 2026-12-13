---
id: FEAT-245
title: "CoachMark: chú thích nhỏ chỉ vào một widget thật, không chặn màn hình, hiện một lần, có thể đóng"
type: feature
layer: lib/presentation/widgets/common
priority: P4
effort: M
source: "Đề xuất của Claude 2026-12-08 (sau đợt 0.12.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `TutorialSequence` và `SpotlightOverlay` (làm tối màn hình và khoét sáng, chặn thao tác phía dưới), `TooltipBubble` (bong bóng tĩnh), `OnboardingCoordinatorService` (nhớ đã xem). `SpotlightOverlay` dùng một thanh chắn (`GestureDetector` ở `spotlight_overlay.dart` quanh dòng 118) nuốt thao tác chạm, còn `TooltipBubble` chỉ là bong bóng tĩnh không tự định vị theo widget đích. Chưa có kiểu gợi ý nhẹ gắn vào một widget mà không chặn người chơi tiếp tục thao tác.

## Rủi ro đã nêu

Rất dễ trùng `TutorialSequence` hoặc `TooltipBubble`. Bước 1 phải đọc cả hai và ghi ranh giới; nếu chỉ cần thêm chế độ 'không chặn' cho `SpotlightOverlay` thì dừng và báo owner thay vì tạo widget mới. Tránh gợi ý che nút quan trọng hoặc xuất hiện lặp gây khó chịu.

## Phạm vi đề xuất

- `CoachMark({required target (GlobalKey), required message, onDismiss, placement (auto/above/below)})` hiển thị qua `Overlay` (theo mẫu `ToastBanner`, vì route không dùng được trên `GameWidget`), vị trí theo `RenderBox` của `target` và tự đổi bên khi sát mép; mũi tên chỉ đúng tâm đích; chạm vào gợi ý hoặc nơi khác thì đóng, KHÔNG chặn chạm xuống widget bên dưới.
- `CoachMark.showOnce(context, id, ...)` dùng `OnboardingCoordinatorService` nếu có (không có thì hiện mỗi lần), ghi đã xem khi đóng.
- Theo dõi: `target` rời màn hình hoặc bị gỡ thì gợi ý tự đóng, xoay màn hình thì định vị lại, RTL, giảm chuyển động (hiện ngay, không trượt), semantics (live region đọc `message`), không rò `OverlayEntry`.

## Câu hỏi mở

Gợi ý có tự biến mất sau N giây không. Đề xuất: không tự biến mất (người chơi có thể chưa kịp đọc); chỉ đóng khi chạm hoặc khi `target` biến mất; app muốn hẹn giờ thì tự gọi `dismiss`.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. (đã đọc và so sánh, xem Kết quả thực hiện; API chưa chốt vì chờ quyết định của owner) Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở"; hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết widget trong `lib/presentation/widgets/common/` + export trong `common_widgets.dart` + invariant constructor bằng `ArgumentError`.
- [x] 3. Test widget: trạng thái chính, biên, disabled, RTL, text scale 2.0, giảm chuyển động; mutation check (từng đột biến có giới hạn thời gian, baseline xanh trước).
- [x] 4. Fixture `runViewportSweep` (568x320, 640x320 @1x; 568x320 @2x text); thêm vào `example/lib/screens/widget_showcase_screen.dart` + test demo; `cd example && flutter test` pass.
- [x] 5. Accessibility: nhãn semantics, vùng chạm >= 44dp, `dart run tool/accessibility_audit_check.dart --minSeverity=info` sạch (mọi chữ hiển thị là tham số có mặc định). Kiểm TalkBack thật đang HOÃN theo owner (2026-12-08), không đưa vào bước này.
- [x] 6. Commit + push widget và test (chưa golden); `gh workflow run regenerate-goldens.yml --ref main`, tải artifact `regenerated-goldens`, kiểm ảnh không trống, CHỈ chép PNG của widget này vào `test/widget/goldens/goldens/` (không sinh trên macOS), commit + push. Widget có ô nhập bỏ ca `locale-vi`.
- [x] 7. API snapshot + CHANGELOG `## Unreleased`.
- [x] 8. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Ranh giới với `TutorialSequence`/`TooltipBubble` được ghi; nếu chỉ là một chế độ của cái có sẵn thì đóng task với kết luận đó.
- [x] Chạm xuyên qua gợi ý xuống widget bên dưới vẫn hoạt động (test).
- [x] Đích bị gỡ giữa chừng không để lại overlay hay lỗi (test + leak tracking).
- [x] `showOnce` chỉ hiện một lần khi có coordinator.

## Lệnh kiểm chứng nhanh

- `flutter test test/widget/common/coach_mark_test.dart`

## Kết quả thực hiện

### Bước 1: so sánh với `TutorialSequence`, `SpotlightOverlay`, `TooltipBubble` (2026-12-13)

| | `SpotlightOverlay` / `TutorialSequence` | `TooltipBubble` | `CoachMark` (task này) |
|---|---|---|---|
| Chặn thao tác bên dưới | CÓ: phủ cả màn hình, một `GestureDetector` toàn màn hình bắt chạm để `onDismiss` (`spotlight_overlay.dart` quanh dòng 118) | không (chỉ là một widget) | không |
| Tự định vị theo widget đích | có, qua `GlobalKey` của đích, nhưng phải gắn làm `Positioned.fill` anh em trong một `Stack` | KHÔNG: người gọi tự đặt chỗ và tự chọn hướng mũi tên | có, qua `Overlay` (như `ToastBanner`, chạy được trên `GameWidget`) |
| Làm tối màn hình | có | không | không |
| Nhớ đã xem một lần | không (`TutorialSequence` ghi analytics, không ghi "đã xem") | không | có, qua `OnboardingCoordinatorService` |
| Tự đóng khi đích biến mất | không rõ/không | không | có |

- Khoảng trống thật: gợi ý nhẹ, không làm tối, không chặn thao tác, tự bám theo widget đích và nhớ đã hiện. `SpotlightOverlay` không thể là chế độ "không chặn" một cách tự nhiên vì toàn bộ thiết kế của nó là làm tối và bắt chạm; thêm cờ vào đó sẽ biến nó thành hai widget trong một.
- Cách làm rẻ nhất, không nhân đôi giao diện: `CoachMark` chỉ là phần định vị + `Overlay` + "hiện một lần", và VẼ bằng `TooltipBubble` có sẵn (không thêm kiểu bong bóng mới).
- Đề xuất của Claude: LÀM, cỡ M như ghi, vì khoảng trống là thật và có bằng chứng. Rủi ro cần canh: gợi ý che nút quan trọng hoặc xuất hiện lặp.
- Trạng thái: CHỜ QUYẾT ĐỊNH CỦA OWNER.

### Kết quả thực hiện (cài đặt, 2026-12-13)

- Quyết định của owner: LÀM, vẽ bằng `TooltipBubble` có sẵn (không thêm kiểu bong bóng mới).
- API: `CoachMark.show(context, {target (GlobalKey), message, placement = auto, color, duration, onDismissed}) -> CoachMarkHandle?`, `CoachMark.showOnce(context, {id, version, ...})`, `CoachMarkHandle.dismiss()`, `CoachMarkPlacement {auto, above, below}`. Hiện trong `Overlay` gốc (như `ToastBanner`, chạy được trên `GameWidget`). Trả `null` khi đích chưa gắn vào cây hoặc (showOnce) đã xem rồi.
- Không chặn thao tác bên dưới: một lớp `Listener` trong suốt toàn màn hình đóng gợi ý khi có chạm bất kỳ nhưng vẫn để chạm tới widget bên dưới; chỉ bubble nhận chạm riêng (chạm vào là đóng). Có test: chạm đích, chạm chỗ khác và cuộn danh sách bên dưới đều hoạt động.
- Bám đích: đọc lại vị trí sau mỗi khung hình ĐÃ xảy ra (không tự xin thêm khung nên lúc nhàn rỗi không tốn gì, có test `hasScheduledFrame == false`). Đích bị gỡ thì gợi ý tự đóng; đích bị cuộn ra ngoài màn hình thì ẩn đi và hiện lại khi cuộn về (không đóng).
- Vị trí: `auto` chọn phía còn nhiều chỗ hơn, bubble rộng tối đa 260 và luôn cách mép màn hình 8, mũi tên chỉ đúng tâm đích (lật theo RTL), có test cả các mép trái/phải và RTL.
- `showOnce`: dùng `OnboardingCoordinatorService` (khoá `coach_mark:<id>`, có `version`); chỉ ghi "đã xem" khi gợi ý ĐÓNG (không ghi lúc hiện, không ghi khi đích không có), không có service thì hiện mỗi lần.
- Giảm chuyển động: hiện ngay không mờ dần. Semantics: một nút live-region đọc nội dung và có hành động tap để đóng. Không có kiểm TalkBack thật (owner hoãn).
- Bản nháp đầu của tôi có 4 lỗi, test và đọc lại đã bắt: thiếu "chạm chỗ khác thì đóng", dùng `Future.delayed` không huỷ được (sẽ rò timer), `dispose` giữa lúc mờ dần có thể không giải phóng entry, và lúc đầu có vòng `scheduleFrame` liên tục (đã bỏ).
- Test: 37 case widget + 1 test demo showcase. Mutation: 38 đột biến lượt đầu; sống sót 4 (màu mặc định, timer không huỷ, cờ live region, đóng khi `_closing`), hai neo đột biến bị trượt do định dạng; sau khi thêm test về màu, timer, live region, lề 8, ẩn khi ngoài màn hình: chạy lại 10 đột biến liên quan, đều bị bắt. Riêng "bỏ guard `_closing`" vẫn sống sót vì `_fade.reverse()` lần hai không có hiệu ứng quan sát được; giữ lại như mã phòng thủ.
- Kiểm tra trợ năng: cảnh báo `rtlDirectionalSafety` (dùng `Positioned(left:)`) được thêm vào baseline kèm lý do (vị trí lấy từ toạ độ vật lý của đích nên left tuyệt đối mới đúng), cùng tiền lệ `spotlight_overlay.dart`.
- Sửa thêm: demo mới có nhãn `Taps: N` trùng với demo squash/stretch cũ và làm vỡ test cũ IDEA-08; đã đổi sang `Counted: N`.
- Golden: `batch_m_coach_mark_golden_test.dart` (hint dưới và trên đích), 14 ảnh Linux. Hai bài học: (1) lần đầu ảnh KHÔNG có bong bóng, vì ảnh chụp lấy `RepaintBoundary` của trang còn hint nằm ở `Overlay` gốc ngoài vùng đó; tôi đã nhìn ảnh, không chép, và đổi test sang chụp cả `MaterialApp` (có thêm kiểm `TooltipBubble` thật sự hiện trước khi chụp). (2) Ảnh mới lộ ra chữ bị gạch chân vàng đôi vì `Overlay` không có `Material`; đã bọc `Material(transparency)` và thêm test (đột biến bỏ Material bị bắt). Vầng tím hình chữ nhật quanh bong bóng là cách vẽ sẵn của `TooltipBubble` (ảnh golden cũ giống hệt), không sửa ở đây.
- Giới hạn: chưa kiểm trên thiết bị thật ở build có `CoachMark` (APK dùng để kiểm Pixel được build trước khi viết xong widget); test host + golden Linux là bằng chứng hiện có. TalkBack hoãn theo owner.
