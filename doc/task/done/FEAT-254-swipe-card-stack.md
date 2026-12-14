---
id: FEAT-254
title: "SwipeCardStack: xếp thẻ vuốt trái/phải để chọn hoặc bỏ (widget, dùng lại SwipeClassifier)"
type: feature
layer: lib/presentation/widgets/common
priority: P4
effort: M
source: "Đề xuất của Claude 2026-12-13 (sau 0.12.0 và đợt FEAT-240..247), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `SwipeClassifier`/`SwipeDirectionDetector` (nhận hướng vuốt), `OnboardingCarousel` (vuốt trang), `SwipeableActionTile`. KHÔNG có chồng thẻ kéo được và bay đi khi thả (kiểu chọn nhanh).

## Rủi ro đã nêu

Nhiều trạng thái hoạt ảnh (kéo, xoay nhẹ, bay đi, quay về), dễ gây khó chịu với người dùng nhạy chuyển động; phải có giảm chuyển động và một đường đi không cần vuốt (nút Chọn/Bỏ) cho trợ năng. Không thêm tải ảnh hay dữ liệu: nội dung thẻ do app cấp.

## Phạm vi đề xuất

- `SwipeCardStack<T>({required items, required cardBuilder, onSwiped(item, SwipeDecision), maxVisible = 3, allowUndoLast})`: kéo thẻ trên cùng, quá ngưỡng thì bay đi và gọi `onSwiped`, chưa quá thì quay về; nút Chọn/Bỏ tuỳ chọn (luôn có khi bật trợ năng); `controller` để vuốt bằng mã (`swipeLeft/Right`, `undoLast`).
- Giảm chuyển động: thẻ biến mất ngay, không bay. Semantics: thẻ trên cùng đọc nội dung, hành động tăng/giảm hoặc nút để quyết định. RTL: trái/phải theo hướng chữ đọc ('bỏ' là phía bắt đầu).
- Test: kéo qua/không qua ngưỡng, vuốt nhanh (vận tốc) dù chưa quá ngưỡng, danh sách rỗng và một thẻ, thêm thẻ mới giữa chừng, huỷ giữa cú kéo (cancel), RTL, text scale 2.0, không rò controller.

## Câu hỏi mở

Có cho vuốt lên/xuống không. Đề xuất: chỉ trái/phải (hai quyết định), vuốt lên để task khác nếu có nhu cầu.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API trong "Kết quả thực hiện"; hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết widget trong `lib/presentation/widgets/common/` + export trong `common_widgets.dart` + invariant constructor bằng `ArgumentError`.
- [x] 3. Test widget: trạng thái chính, biên, RTL, text scale 2.0, giảm chuyển động; mutation check (baseline xanh, giới hạn thời gian).
- [x] 4. `runViewportSweep`; thêm vào `example/lib/screens/widget_showcase_screen.dart` + test demo (nhãn demo phải duy nhất, tránh trùng finder của test cũ); `cd example && flutter test` pass.
- [x] 5. Accessibility: semantics, vùng chạm >= 44dp, `dart run tool/accessibility_audit_check.dart --minSeverity=info` sạch. TalkBack thật đang HOÃN theo owner (2026-12-08).
- [x] 6. Commit + push; `gh workflow run regenerate-goldens.yml --ref main`; TẢI và NHÌN ảnh (widget vẽ trong Overlay phải chụp cả `MaterialApp`, không chụp mục tiêu trang, xem memory golden-overlay), kiểm ảnh không trống, chỉ chép PNG của widget này; widget có ô nhập bỏ ca `locale-vi`.
- [x] 7. API snapshot + CHANGELOG `## Unreleased`.
- [x] 8. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Có đường đi không cần vuốt (nút) và semantics đủ để quyết định bằng trình đọc màn hình.
- [x] Giảm chuyển động tắt hoạt ảnh bay nhưng vẫn gọi `onSwiped` đúng.
- [x] Huỷ giữa cú kéo không để lại thẻ lệch vị trí.
- [x] Golden Linux đã nhìn bằng mắt trước khi chép.

## Lệnh kiểm chứng nhanh

- `flutter test test/widget/common/swipe_card_stack_test.dart`

## Kết quả thực hiện

- API (`lib/presentation/widgets/common/swipe_card_stack.dart`, xuất qua `common_widgets.dart`): `SwipeCardStack<T>({items, cardBuilder, onSwiped(item, SwipeDecision), pickLabel, skipLabel, undoLabel, onUndone, controller, emptyBuilder, maxVisible = 3, allowUndoLast = false, showButtons = true, thresholdFraction = 0.3, flingVelocity = 700})`, `SwipeDecision { skip, pick }`, `SwipeCardController` (`swipePick`, `swipeSkip`, `undoLast`, `canUndo`).
- Dùng "Đề xuất" cho các điểm mở: nhãn nút do app cấp (widget không có chuỗi dịch riêng); `skip` là phía BẮT ĐẦU, `pick` là phía KẾT THÚC nên đảo theo RTL; `onSwiped` gọi ngay lúc thả (không đợi hoạt ảnh) để không mất quyết định nếu đóng màn hình giữa chừng; undo một lần, có `onUndone` để app hoàn tác; chỉ vuốt ngang để không tranh cuộn dọc. Không dùng `SwipeClassifier` (chỉ cần ngưỡng khoảng cách/vận tốc theo chiều ngang, tự tính gọn hơn) nên khác dòng tiêu đề task.
- Đường đi không cần vuốt: hai nút Chọn/Bỏ (luôn hiện khi bật trình đọc màn hình), nút Hoàn tác, và hai hành động semantics trên thẻ trên cùng (test thật gọi cả hai). Giảm chuyển động: không nghiêng, không bay đi, không trượt về; thẻ vẫn theo ngón tay khi kéo. Dùng `NeonTheme.reducedMotion(context)` (bản kiểm accessibility của repo yêu cầu).
- Lỗi thiết kế tìm thấy khi NHÌN ảnh golden đầu tiên: các thẻ phía dưới hoàn toàn bị thẻ trên che (độ lệch dọc bị co thu nhỏ triệt tiêu) nên chồng thẻ nhìn như một thẻ; đã sửa (thu nhỏ quanh mép trên, lệch bù + 12 px lộ ra mỗi tầng, chừa chỗ phía dưới để không chạm nút), thêm test hình học và test chồng sâu (`maxVisible` 10).
- Test: 54 case widget (kéo, ngưỡng, vận tốc thả thắng vị trí, cử chỉ bị huỷ không bao giờ quyết định, nhặt thẻ đang quay về, RTL, hướng bay, giảm chuyển động, nút, controller, undo, đổi `items`, semantics, vòng đời, viewport sweep 1.0x và 2.0x chữ) + 1 test demo ví dụ + 7 ảnh golden (baseline, dark, locale-vi, RTL, chữ 1.3x và 2.0x, giảm chuyển động) sinh từ workflow Linux, đã MỞ XEM ảnh baseline/dark/2.0x: không trống, chồng thẻ hiện rõ. Chữ trong ảnh là khối vì font test (Ahem), như các golden khác. Widget không có ô nhập nên bỏ qua ca nhập liệu.
- Mutation: 58 đột biến chạy qua 3 đợt. Đợt 1: 8 sống sót (hướng flick bị bỏ, cờ cử chỉ huỷ không reset, undo luôn bật, nút không tắt khi đang bay, thu nhỏ danh sách không kẹp, nhặt thẻ không giữ vị trí, thẻ dưới nhận chạm), đều là thiếu test, đã thêm; 1 là mã thừa (`_undoable = allowUndoLast`, vì `canUndo` đã kiểm cờ) nên đơn giản hoá; cờ "reset khi thả" cũng thừa (đã bỏ). Đợt 2 và 3: 0 sống sót, kể cả hành động semantics "Chọn" (neo đầu bị trượt, đã sửa test và chạy lại bắt được).
- Chưa làm: kiểm trên máy thật (TalkBack HOÃN theo owner 2026-12-08; chưa chạy thử vuốt thật trên điện thoại, chỉ cử chỉ mô phỏng); không có thẻ vuốt lên/xuống.
- Cổng cuối (2026-12-14): `flutter analyze` (gốc và example) sạch; 5209 test gốc và 512 test example xanh; API check, dartdoc, accessibility (--minSeverity=info), SBOM, asset license, performance budget, deprecation đạt. CI trên Linux cho các golden mới: xem lần chạy sau commit này.
