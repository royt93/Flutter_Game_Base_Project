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
- [ ] 2. Viết widget trong `lib/presentation/widgets/common/` + export trong `common_widgets.dart` + invariant constructor bằng `ArgumentError`.
- [ ] 3. Test widget: trạng thái chính, biên, disabled, RTL, text scale 2.0, giảm chuyển động; mutation check (từng đột biến có giới hạn thời gian, baseline xanh trước).
- [ ] 4. Fixture `runViewportSweep` (568x320, 640x320 @1x; 568x320 @2x text); thêm vào `example/lib/screens/widget_showcase_screen.dart` + test demo; `cd example && flutter test` pass.
- [ ] 5. Accessibility: nhãn semantics, vùng chạm >= 44dp, `dart run tool/accessibility_audit_check.dart --minSeverity=info` sạch (mọi chữ hiển thị là tham số có mặc định). Kiểm TalkBack thật đang HOÃN theo owner (2026-12-08), không đưa vào bước này.
- [ ] 6. Commit + push widget và test (chưa golden); `gh workflow run regenerate-goldens.yml --ref main`, tải artifact `regenerated-goldens`, kiểm ảnh không trống, CHỈ chép PNG của widget này vào `test/widget/goldens/goldens/` (không sinh trên macOS), commit + push. Widget có ô nhập bỏ ca `locale-vi`.
- [ ] 7. API snapshot + CHANGELOG `## Unreleased`.
- [ ] 8. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Ranh giới với `TutorialSequence`/`TooltipBubble` được ghi; nếu chỉ là một chế độ của cái có sẵn thì đóng task với kết luận đó.
- [ ] Chạm xuyên qua gợi ý xuống widget bên dưới vẫn hoạt động (test).
- [ ] Đích bị gỡ giữa chừng không để lại overlay hay lỗi (test + leak tracking).
- [ ] `showOnce` chỉ hiện một lần khi có coordinator.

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
