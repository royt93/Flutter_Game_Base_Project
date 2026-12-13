---
id: FEAT-246
title: "ToastBanner xếp hàng: nhiều thông báo nối tiếp không chồng nhau (tuỳ chọn gộp trùng lặp)"
type: feature
layer: lib/presentation/widgets/common
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-08 (sau đợt 0.12.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

`ToastBanner.show` chèn một `OverlayEntry` tự gỡ sau `duration`; gọi liên tiếp thì các toast chồng lên nhau. Đã tái hiện bằng một test thăm dò tạm (2026-12-08, `MaterialApp` + `Scaffold`, 3 lần gọi liên tiếp): cả ba cùng hiện, cùng toạ độ trên cùng (y=17.3), nên che nhau hoàn toàn; test thăm dò đã xoá, bước 2 phải viết lại thành test thật (đỏ trước khi sửa).

## Rủi ro đã nêu

Có thể chỉ cần thêm tham số/hành vi cho `ToastBanner.show` thay vì lớp mới: bước 1 quyết định và báo owner. Không đổi hành vi mặc định gây vỡ app đang dùng (nếu đổi mặc định thì ghi **Behavior change** trong CHANGELOG).

## Phạm vi đề xuất

- Thêm chế độ xếp hàng: `ToastBanner.show(..., queue: true)` (hoặc `ToastQueue`): toast kế tiếp chỉ hiện khi toast trước đã ẩn xong; tối đa `maxQueued` mục (mặc định 5, tràn thì bỏ mục cũ nhất chưa hiện); `dedupe: true` bỏ toast có cùng nội dung đang hiện hoặc đang chờ.
- Toàn bộ chạy qua một hàng đợi theo từng `Overlay`; `Overlay` bị gỡ giữa chừng thì xoá hàng đợi và không rò `OverlayEntry` (đã từng sửa lỗi tương tự ở ENH-117).
- Test: ba toast liên tiếp hiện lần lượt không chồng, `maxQueued` bỏ đúng mục, dedupe, gỡ Overlay giữa chừng, giảm chuyển động, không rò (leak tracking).

## Câu hỏi mở

Có đổi mặc định (xếp hàng luôn bật) hay giữ nguyên và chỉ thêm tuỳ chọn. Đề xuất: giữ nguyên mặc định, thêm tuỳ chọn, để không vỡ app hiện có.

## Các bước (mỗi bước một commit, tick khi xong)

- [ ] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở"; hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [ ] 2. Viết widget trong `lib/presentation/widgets/common/` + export trong `common_widgets.dart` + invariant constructor bằng `ArgumentError`.
- [ ] 3. Test widget: trạng thái chính, biên, disabled, RTL, text scale 2.0, giảm chuyển động; mutation check (từng đột biến có giới hạn thời gian, baseline xanh trước).
- [ ] 4. Fixture `runViewportSweep` (568x320, 640x320 @1x; 568x320 @2x text); thêm vào `example/lib/screens/widget_showcase_screen.dart` + test demo; `cd example && flutter test` pass.
- [ ] 5. Accessibility: nhãn semantics, vùng chạm >= 44dp, `dart run tool/accessibility_audit_check.dart --minSeverity=info` sạch (mọi chữ hiển thị là tham số có mặc định). Kiểm TalkBack thật đang HOÃN theo owner (2026-12-08), không đưa vào bước này.
- [ ] 6. Commit + push widget và test (chưa golden); `gh workflow run regenerate-goldens.yml --ref main`, tải artifact `regenerated-goldens`, kiểm ảnh không trống, CHỈ chép PNG của widget này vào `test/widget/goldens/goldens/` (không sinh trên macOS), commit + push. Widget có ô nhập bỏ ca `locale-vi`.
- [ ] 7. API snapshot + CHANGELOG `## Unreleased`.
- [ ] 8. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Test tái hiện toast chồng nhau ở hành vi cũ trước khi sửa (đỏ), rồi xanh với chế độ xếp hàng.
- [ ] Hành vi mặc định không đổi (test cũ pass).
- [ ] Gỡ `Overlay` giữa chừng không để lại entry hay lỗi.
- [ ] Hàng đợi bị chặn bởi `maxQueued`.

## Lệnh kiểm chứng nhanh

- `flutter test test/widget/common/toast_banner_test.dart test/widget/common/toast_queue_test.dart`
