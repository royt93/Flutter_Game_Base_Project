---
id: FEAT-229
title: "DialogueBox: hộp hội thoại NPC/hướng dẫn, chữ hiện dần, chọn câu trả lời"
type: feature
layer: lib/presentation/widgets/common
priority: P4
effort: M
source: "Đề xuất của Claude 2026-11-23 (widget cho app casual), owner chọn đưa vào backlog"
---

Quét `lib`: không có typewriter/dialogue. Dùng cho game phiêu lưu, visual novel nhẹ, tutorial có nhân vật (bổ sung cho `tutorial_sequence`, vốn là spotlight trên UI thật).

## Rủi ro đã nêu

Phạm vi dễ phình (kịch bản, nhánh, nhân vật). Giữ ở mức một hộp hiển thị: nội dung và logic nhánh do app cấp.

## Phạm vi đề xuất

- `DialogueBox(speaker?, text, onNext, choices?)`: chữ hiện dần theo tốc độ, bấm một lần để hiện hết, bấm lần hai để tiếp; `choices` 0-4 nút; reduced motion thì hiện nguyên câu ngay.
- Semantics: screen reader đọc nguyên câu một lần (không đọc từng ký tự); nút tiếp/chọn có nhãn; RTL; text scale 2x không tràn (hộp tự cao lên/cuộn).
- Ký tự Unicode tổ hợp/emoji: cắt theo grapheme cluster, không cắt giữa ký tự (dùng `characters` có sẵn trong Flutter).
- Test: tiến trình chữ, bỏ qua, chọn câu trả lời, câu rỗng, câu rất dài, dispose không rò timer.

## Chuẩn của repo cho widget mới (bắt buộc)

- Đặt trong `lib/presentation/widgets/common/`, export qua `common_widgets.dart`, thêm vào `example/lib/screens/widget_showcase_screen.dart` (tài liệu sống) và cập nhật `tool/api_snapshot.json` + CHANGELOG.
- Fixture `runViewportSweep` (568x320 và 640x320 landscape, 1x text; 568x320 ở 2x text) cho layout/tràn.
- Golden: commit widget + test trước, sinh baseline bằng workflow `regenerate-goldens.yml` trên Linux, chỉ chép PNG thay đổi (KHÔNG sinh trên macOS).
- Accessibility: nhãn semantics đúng, vùng chạm >= 44-48dp, kiểm tra RTL, `tool/accessibility_audit_check.dart` pass; thiết bị thật (S24U) chỉ khi cần.
- Mọi invariant constructor kiểm bằng `ArgumentError`, không chỉ `assert` (ENH-85). Không thêm dependency.

## Câu hỏi mở

Có ảnh chân dung nhân vật không. Đề xuất: slot widget tuỳ chọn do app cấp, kit không giữ ảnh.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Đọc widget liên quan đã có (ghi trong mục Hiện trạng) và chốt API `DialogueBox` bằng 3-5 dòng trong mục "Kết quả thực hiện", chỉ code sau khi chốt.
- [x] 2. Viết `DialogueBox` + export trong `common_widgets.dart` + invariant constructor bằng `ArgumentError`.
- [x] 3. Cắt chữ theo grapheme cluster (`characters`), test emoji/chữ tổ hợp; dispose không rò timer.
- [x] 4. Test: bấm một lần hiện hết, bấm lần hai tiếp; reduced motion hiện nguyên câu; `choices` 0-4 (ngoài là `ArgumentError`).
- [x] 5. Viết test widget: trạng thái chính, biên, disabled, RTL, text scale 2.0 (không tràn); chạy mutation check (bỏ logic chính, test phải đỏ).
- [x] 6. Thêm fixture `runViewportSweep` (568x320, 640x320 @1x; 568x320 @2x text).
- [x] 7. Thêm vào `widget_showcase_screen.dart`; chạy `flutter test` trong `example/` (showcase không tràn).
- [x] 8. Kiểm accessibility: nhãn semantics, vùng chạm >= 44dp, `dart run tool/accessibility_audit_check.dart` pass.
- [x] 9. Commit + push widget và test, CHƯA có golden. Chạy `gh workflow run regenerate-goldens.yml --ref main`, tải artifact `regenerated-goldens`, chỉ chép PNG của widget này vào `test/widget/goldens/goldens/` (KHÔNG chép cả artifact, KHÔNG sinh trên macOS), commit + push.
- [x] 10. Cập nhật API snapshot + CHANGELOG: `dart run tool/api_compatibility.dart snapshot` rồi `check` (export công khai mới); ghi CHANGELOG `## Unreleased`.
- [x] 11. Chạy cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả vào "Kết quả thực hiện", chuyển file sang `doc/task/done/` (kiểm staged diff trước khi commit, tránh race git mv).

## Tiêu chí nghiệm thu

- [x] Screen reader đọc nguyên câu một lần, không từng ký tự.
- [x] Câu rất dài không tràn (cuộn/tự cao).

## Lệnh kiểm chứng nhanh

- `flutter test test/widget/common`

## Kết quả thực hiện

- API: `DialogueBox({speaker, required text, required onNext, choices = [], onChoice, charactersPerSecond = 40})`. Quyết định owner: khi có `choices`, chỉ nút lựa chọn mới đi tiếp (bấm hộp sau khi hiện hết không gọi `onNext`); tốc độ chữ là tham số, `0` = hiện ngay.
- Chữ hiện bằng một `AnimationController` (không dùng `Timer`), cắt theo grapheme cluster (`characters`, không thêm dependency), dispose đúng. Ban đầu tôi dùng `Timer.periodic` + `Stopwatch` và test bắt được lỗi (đồng hồ test không chạy `Stopwatch`), nên đổi sang controller.
- Giảm chuyển động hoặc tốc độ 0: hiện nguyên câu ngay. Đổi `text` thì chạy lại. Screen reader đọc "người nói: câu" một lần và có hành động tap giống bấm; chữ đang gõ không bị đọc từng ký tự.
- Câu dài cuộn trong hộp (`SingleChildScrollView`), không tràn ở 320x480 chữ 2x. Kiểm ràng buộc constructor: text rỗng, tốc độ âm, quá 4 lựa chọn, nhãn rỗng/trùng, có `choices` mà thiếu `onChoice`.
- Test: 20 case widget (validation, gõ dần, bấm một lần/hai lần, giảm chuyển động, emoji và chữ tổ hợp không bị cắt đôi, không rò timer, lựa chọn, semantics, RTL, câu dài, viewport sweep 1x/2x) + 1 test demo showcase. Mutation: 19 thay đổi đều bị bắt (gồm bỏ cuộn).
- Golden: `batch_j_dialogue_box_golden_test.dart` (có/không có lựa chọn), 14 ảnh sinh bằng workflow Linux, đã kiểm không ảnh trống.
- Giới hạn: không có nhánh hội thoại hay kịch bản (app tự cấp); không có hiệu ứng âm thanh gõ chữ.

