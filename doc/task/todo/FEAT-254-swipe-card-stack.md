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

- [ ] 1. Chốt API trong "Kết quả thực hiện"; hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết widget trong `lib/presentation/widgets/common/` + export trong `common_widgets.dart` + invariant constructor bằng `ArgumentError`.
- [ ] 3. Test widget: trạng thái chính, biên, RTL, text scale 2.0, giảm chuyển động; mutation check (baseline xanh, giới hạn thời gian).
- [ ] 4. `runViewportSweep`; thêm vào `example/lib/screens/widget_showcase_screen.dart` + test demo (nhãn demo phải duy nhất, tránh trùng finder của test cũ); `cd example && flutter test` pass.
- [ ] 5. Accessibility: semantics, vùng chạm >= 44dp, `dart run tool/accessibility_audit_check.dart --minSeverity=info` sạch. TalkBack thật đang HOÃN theo owner (2026-12-08).
- [ ] 6. Commit + push; `gh workflow run regenerate-goldens.yml --ref main`; TẢI và NHÌN ảnh (widget vẽ trong Overlay phải chụp cả `MaterialApp`, không chụp mục tiêu trang, xem memory golden-overlay), kiểm ảnh không trống, chỉ chép PNG của widget này; widget có ô nhập bỏ ca `locale-vi`.
- [ ] 7. API snapshot + CHANGELOG `## Unreleased`.
- [ ] 8. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Có đường đi không cần vuốt (nút) và semantics đủ để quyết định bằng trình đọc màn hình.
- [ ] Giảm chuyển động tắt hoạt ảnh bay nhưng vẫn gọi `onSwiped` đúng.
- [ ] Huỷ giữa cú kéo không để lại thẻ lệch vị trí.
- [ ] Golden Linux đã nhìn bằng mắt trước khi chép.

## Lệnh kiểm chứng nhanh

- `flutter test test/widget/common/swipe_card_stack_test.dart`
