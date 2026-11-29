---
id: FEAT-225
title: "QuantityStepper: nút +/- chọn số lượng có min/max, giữ để tăng nhanh"
type: feature
layer: lib/presentation/widgets/common
priority: P4
effort: S
source: "Đề xuất của Claude 2026-11-23 (widget cho app casual), owner chọn đưa vào backlog"
---

`shop_item_card` chưa có chọn số lượng; dùng được trong shop, crafting, inventory.

## Phạm vi đề xuất

- `QuantityStepper(value, onChanged, min, max, step)`: `min <= max`, `step > 0` (kiểm bằng `ArgumentError`), nút bị vô hiệu ở biên, giữ nút để tăng nhanh (timer huỷ khi dispose/rời khỏi cây, tăng tốc dần có giới hạn), không bao giờ vượt biên.
- Semantics: dạng adjustable (increment/decrement) để screen reader tăng/giảm; hiển thị giá trị qua `fmtNum` (locale).
- Test: giữ nhanh dừng khi thả, không rò timer sau dispose, biên, RTL đặt nút đúng phía.

## Chuẩn của repo cho widget mới (bắt buộc)

- Đặt trong `lib/presentation/widgets/common/`, export qua `common_widgets.dart`, thêm vào `example/lib/screens/widget_showcase_screen.dart` (tài liệu sống) và cập nhật `tool/api_snapshot.json` + CHANGELOG.
- Fixture `runViewportSweep` (568x320 và 640x320 landscape, 1x text; 568x320 ở 2x text) cho layout/tràn.
- Golden: commit widget + test trước, sinh baseline bằng workflow `regenerate-goldens.yml` trên Linux, chỉ chép PNG thay đổi (KHÔNG sinh trên macOS).
- Accessibility: nhãn semantics đúng, vùng chạm >= 44-48dp, kiểm tra RTL, `tool/accessibility_audit_check.dart` pass; thiết bị thật (S24U) chỉ khi cần.
- Mọi invariant constructor kiểm bằng `ArgumentError`, không chỉ `assert` (ENH-85). Không thêm dependency.

## Câu hỏi mở

Cho gõ số trực tiếp hay chỉ +/-. Đề xuất: chỉ +/-.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Đọc widget liên quan đã có (ghi trong mục Hiện trạng) và chốt API `QuantityStepper` bằng 3-5 dòng trong mục "Kết quả thực hiện", chỉ code sau khi chốt.
- [x] 2. Viết `QuantityStepper` + export trong `common_widgets.dart` + invariant constructor bằng `ArgumentError`.
- [x] 3. Test timer giữ-để-tăng: dừng khi thả, không rò sau dispose (`tester.pumpWidget(SizedBox())` rồi kiểm không còn timer), tăng tốc có trần.
- [x] 4. Viết test widget: trạng thái chính, biên, disabled, RTL, text scale 2.0 (không tràn); chạy mutation check (bỏ logic chính, test phải đỏ).
- [x] 5. Thêm fixture `runViewportSweep` (568x320, 640x320 @1x; 568x320 @2x text).
- [x] 6. Thêm vào `widget_showcase_screen.dart`; chạy `flutter test` trong `example/` (showcase không tràn).
- [x] 7. Kiểm accessibility: nhãn semantics, vùng chạm >= 44dp, `dart run tool/accessibility_audit_check.dart` pass.
- [x] 8. Commit + push widget và test, CHƯA có golden. Chạy `gh workflow run regenerate-goldens.yml --ref main`, tải artifact `regenerated-goldens`, chỉ chép PNG của widget này vào `test/widget/goldens/goldens/` (KHÔNG chép cả artifact, KHÔNG sinh trên macOS), commit + push.
- [x] 9. Cập nhật API snapshot + CHANGELOG: `dart run tool/api_compatibility.dart snapshot` rồi `check` (export công khai mới); ghi CHANGELOG `## Unreleased`.
- [x] 10. Chạy cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả vào "Kết quả thực hiện", chuyển file sang `doc/task/done/` (kiểm staged diff trước khi commit, tránh race git mv).

## Tiêu chí nghiệm thu

- [x] Không bao giờ vượt `[min, max]`.
- [x] Semantics adjustable (increment/decrement).
- [x] `min > max` hoặc `step <= 0` là `ArgumentError`.

## Lệnh kiểm chứng nhanh

- `flutter test test/widget/common`

## Kết quả thực hiện (2026-11-29)

- API: `QuantityStepper({value, onChanged, min, max, step = 1, enabled = true, semanticLabel, initialRepeatDelay = 400ms})`. Chỉ +/−, không nhập bàn phím (owner chốt). `min > max`, `step <= 0`, `initialRepeatDelay < 0` ném `ArgumentError`; `value` ngoài khoảng được hiển thị đã kẹp, bước kế tiếp tính từ giá trị kẹp.
- Giữ nút: lặp sau 400ms, khoảng cách giảm dần từ 160ms xuống tối thiểu 40ms; luôn dừng khi thả, huỷ con trỏ, tắt `enabled`, hoặc dispose; ngón tay thứ hai bị bỏ qua; dừng khi chạm biên mà không gọi `onChanged` thừa. Dùng `Listener` (con trỏ thô) như `HoldToConfirmButton`.
- Semantics: một nút duy nhất với `increasedValue`/`decreasedValue`, hành động tăng/giảm chỉ có khi chưa chạm biên; giá trị qua `fmtNum` (phân tách hàng nghìn theo locale). Vùng chạm mỗi nút 48x48.
- Kiểm thử: 22 test widget (kiểm tra tham số, bấm, biên, kẹp, hold/accelerate/release/cancel/disable/dispose, ngón thứ hai, semantics, RTL, vùng chạm, viewport sweep 320x480/568x320/640x320 @1x và @2x) + golden 7 biến thể từ workflow Linux (run 46228818566; 665–734 màu mỗi ảnh).
- Mutation check (phá mã thật, test phải đỏ): bỏ kẹp biên → đỏ; không dừng khi thả → đỏ; bỏ kiểm `min > max` → đỏ; bỏ hành động tăng của semantics → đỏ; không huỷ timer khi dispose → ban đầu test KHÔNG bắt được (test cũ chỉ so số lần gọi), đã viết lại để dựa vào kiểm tra "Timer still pending" của flutter_test rồi mới đỏ đúng.
- Lỗi phát hiện khi test: một lần `pump` 5 giây bắn mọi nhịp lặp mà không dựng lại cha, nên giá trị cũ bị phát lại 100 lần. Đây là giả lập sai (trên máy thật khung hình dựng lại giữa các nhịp); đã sửa test để bơm theo bước 16ms và giữ code đọc `widget.value` (nguồn sự thật duy nhất). Đã thử cơ chế "giá trị chờ" trong widget rồi bỏ vì làm mã phức tạp hơn mà không giúp ích trên thiết bị.
- Cổng: analyze root + example sạch; 4307 test root + 476 test example đạt; API additive→unchanged sau snapshot; 5 quality-gate sạch. Chưa kiểm trên thiết bị thật.
