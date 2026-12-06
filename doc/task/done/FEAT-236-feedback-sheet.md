---
id: FEAT-236
title: "FeedbackSheet: bảng góp ý (loại, văn bản, tuỳ chọn đính kèm chẩn đoán), kit chỉ lo UI + callback"
type: feature
layer: lib/presentation/widgets/common
priority: P4
effort: M
source: "Đề xuất của Claude 2026-11-23 (widget cho app casual), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm (bằng đọc code)

- `DiagnosticsExportBundle.build(...)` gom chẩn đoán vào một `Map` (có cấu hình đã lọc, nhật ký gần đây) và có `sign(...)`. Doc của nó cảnh báo một nguồn đầu vào "không có redaction nào" và có nhánh `errors['config'] = 'redact failed'`: dữ liệu đính kèm KHÔNG mặc định an toàn để gửi đi.
- `ConsentStateService` có sẵn (consent người dùng). Kit không có backend; chỉ có seam.
- Grep feedback/bug_report/report_problem trong `lib`: không có.

## Rủi ro đã nêu và ràng buộc

Gửi dữ liệu người dùng đi nơi khác là việc nhạy cảm. Ràng buộc: widget KHÔNG gửi gì; nó chỉ gọi `onSubmit(FeedbackSubmission)` do app cấp. Đính kèm chẩn đoán mặc định TẮT, người dùng bật thủ công và xem được nội dung tóm tắt trước khi gửi; nếu app có `ConsentStateService` mà consent chưa cho phép thì ô đính kèm bị vô hiệu kèm lý do. Không log nội dung góp ý.

## Phạm vi đề xuất

- `FeedbackSheet` (qua `showCommonBottomSheet`): chọn loại (lỗi/ý tưởng/khác, danh sách do app cấp, 1-5 loại), ô văn bản (`CandyTextField`, giới hạn độ dài, tối thiểu 1 ký tự sau trim), công tắc đính kèm chẩn đoán (chỉ hiện khi app cấp `diagnosticsBuilder`), nút Gửi (vô hiệu khi rỗng, chặn bấm đúp bằng `async_action_guard`), trạng thái đang gửi/thành công/lỗi (`SdkResult` do `onSubmit` trả).
- Test: nút Gửi rỗng bị vô hiệu, bấm đúp chỉ gửi một lần, `onSubmit` thất bại hiển thị lỗi và cho gửi lại, không đính kèm khi công tắc tắt, consent chưa cho phép thì công tắc vô hiệu.

## Chuẩn của repo cho widget mới (bắt buộc)

- Đặt trong `lib/presentation/widgets/common/`, export qua `common_widgets.dart`, thêm vào `example/lib/screens/widget_showcase_screen.dart` và cập nhật `tool/api_snapshot.json` + CHANGELOG.
- Fixture `runViewportSweep` (568x320 và 640x320 landscape @1x text; 568x320 @2x text).
- Golden: commit widget + test trước, sinh baseline bằng workflow `regenerate-goldens.yml` trên Linux, chỉ chép PNG thay đổi (KHÔNG sinh trên macOS).
- Accessibility: semantics đúng, vùng chạm >= 44-48dp, RTL, `tool/accessibility_audit_check.dart` pass.
- Invariant constructor kiểm bằng `ArgumentError`, không chỉ `assert` (ENH-85). Không thêm dependency.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API `FeedbackSheet` (3-5 dòng) trong "Kết quả thực hiện" trước khi code.
- [x] 2. Viết `FeedbackSheet` + export trong `common_widgets.dart` + `ArgumentError` cho invariant.
- [x] 3. Chốt kiểu `FeedbackSubmission(category, text, diagnostics?)` và `onSubmit -> Future<SdkResult<void>>` trong "Kết quả thực hiện".
- [x] 4. Đọc `diagnostics_export_bundle.dart` và `consent_state_service.dart`; ghi cách app đính kèm an toàn (đã redact) vào dartdoc, và chốt câu chữ cảnh báo về dữ liệu chưa redact.
- [x] 5. Test widget: trạng thái chính, biên, disabled, RTL, text scale 2.0; mutation check (bỏ logic chính, test đỏ).
- [x] 6. Fixture `runViewportSweep`; thêm vào `widget_showcase_screen.dart`; `cd example && flutter test` pass.
- [x] 7. Accessibility: semantics, vùng chạm, `dart run tool/accessibility_audit_check.dart`.
- [x] 8. Commit + push widget và test (chưa golden); `gh workflow run regenerate-goldens.yml --ref main`, tải artifact `regenerated-goldens`, CHỈ chép PNG của widget này vào `test/widget/goldens/goldens/`, commit + push.
- [x] 9. API snapshot + CHANGELOG: `dart run tool/api_compatibility.dart snapshot` rồi `check` (export công khai mới); ghi CHANGELOG `## Unreleased`.
- [x] 10. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả, chuyển sang `doc/task/done/` (kiểm staged diff trước commit).

## Tiêu chí nghiệm thu

- [x] Không gửi gì khi người dùng chưa bấm Gửi; kit không có mã mạng.
- [x] Đính kèm chẩn đoán mặc định tắt và có bản xem trước.
- [x] Bấm đúp chỉ gọi `onSubmit` một lần.
- [x] Thất bại hiển thị lỗi và cho thử lại; văn bản người dùng không bị mất.

## Lệnh kiểm chứng nhanh

- `flutter test test/widget/common test/core/consent_state_service_test.dart`

## Kết quả thực hiện

- API: `FeedbackSheet({required categories (1-5 CandyRadioOption<String>), required onSubmit, onSent, diagnosticsBuilder, diagnosticsSummary, diagnosticsAllowed = true, diagnosticsBlockedReason, maxLength = 1000, và các chuỗi chữ để app dịch})`, mở bằng `FeedbackSheet.show`. `FeedbackSubmission(category, text, diagnostics?)`; `onSubmit` trả `Future<SdkResult<void>>`.
- Quyết định của owner: (1) app truyền cờ `diagnosticsAllowed` và lý do; widget KHÔNG đọc `ConsentStateService` (kit chỉ có consent analytics/personalization, không có loại dành cho chẩn đoán). (2) Sau khi gửi thành công hiện lời cảm ơn rồi gọi `onSent` để app tự đóng bảng.
- Quyền riêng tư: widget không có mã mạng, không log nội dung. Đính kèm chẩn đoán mặc định TẮT; `diagnosticsBuilder` chỉ chạy khi người dùng bật công tắc; có dòng xem trước (tóm tắt do app cấp, hoặc danh sách khoá); bản đính kèm là đúng bản đã xem trước; tắt công tắc thì bỏ đính kèm và xoá bản xem trước. Dartdoc dặn chỉ đính kèm dữ liệu đã redact (ví dụ từ `DiagnosticsExportBundle`, vốn không nhận bản dump storage thô).
- Bấm đúp chỉ gọi `onSubmit` một lần. Tôi không dùng `AsyncActionGuard` như task gợi ý: trạng thái `sending` của chính widget đã vô hiệu nút Gửi ngay lần bấm đầu, đơn giản hơn và được test (bấm hai lần còn một lần gọi). Thất bại giữ nguyên văn bản, hiện lỗi, cho gửi lại; lỗi ném ra được coi như thất bại có thể thử lại và không lộ nội dung lỗi gốc.
- Lỗi tôi tự gây và đã sửa: bản đầu có chạy đua. Nếu bật công tắc, tắt rồi bật lại khi builder cũ còn chạy, kết quả cũ có thể ghi đè hoặc hiện lên. Đã thêm bộ đếm thế hệ (`_generation`) và hai test cho trường hợp đó.
- Sửa `CandyTextField` (widget có sẵn): thêm tham số tuỳ chọn `minLines`, `maxLines`, `maxLength`, `enabled`; mặc định giữ y như cũ (một dòng, không giới hạn, bật). 4 test mới, 5 mutation đều bị bắt (một mutation `counterText` sống sót lần đầu vì test chưa pump khung hình, đã sửa).
- Test: 32 case FeedbackSheet (validation, gửi, đúp, thất bại, thử lại, chẩn đoán tắt/bật/chặn/lỗi/chạy đua, semantics, RTL, viewport sweep 1x/2x) + 1 test demo showcase. 38 mutation chạy trên mã cuối: 36 bị bắt, 2 sống sót ("luôn đính kèm khi gửi" và "không xoá bản xem trước khi tắt"). Cả hai là hai lớp bảo vệ trùng nhau: mỗi cái riêng lẻ không đổi hành vi quan sát được vì lớp kia vẫn chặn; chạy cùng lúc thì test bắt được. Tôi giữ cả hai lớp có chủ ý để phòng sai sót.
- Accessibility: tiêu đề là header, công tắc có nhãn, lỗi và lời cảm ơn là live region; audit lúc đầu báo chuỗi tiếng Anh cố định (mức info) nên đã đưa mọi chữ hiển thị thành tham số có mặc định.
- Golden: `batch_l_feedback_sheet_golden_test.dart` (rỗng, và chẩn đoán bị chặn) 12 ảnh Linux, bỏ ca `locale-vi` như các widget có ô nhập khác (TextField cần MaterialLocalizations). Lần chạy workflow đầu thất bại vì chuyện này.
- Cổng: analyze sạch, 4682 test gốc + 508 test example đạt, api check unchanged, dartdoc coverage, 5 tool quality-gate đạt.
- Giới hạn: chưa kiểm trên thiết bị thật (bàn phím che ô nhập, đọc bằng TalkBack).

