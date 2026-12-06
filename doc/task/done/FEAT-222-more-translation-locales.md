---
id: FEAT-222
title: "Mở rộng app_translations từ 2 lên thêm vài ngôn ngữ (es, pt-BR, id, th, ja) cho 11 key gốc"
type: feature
layer: lib/core
priority: P4
effort: M
source: "Đề xuất của Claude 2026-11-23, owner chọn đưa vào backlog"
---

Kit nhắm khán giả toàn cầu (xem BUG-94: máy mới luôn mở bằng English) nhưng `AppTranslations.supported` chỉ có `en`, `vi`. CLAUDE.md nói file này là mẫu để consumer tự thêm ngôn ngữ.

## Rủi ro đã nêu

Dịch máy cần người bản ngữ duyệt; tăng bề mặt bảo trì; golden theo locale (`locale-vi` hiện là biến thể) có thể cần thêm baseline Linux qua workflow `regenerate-goldens.yml` (không sinh golden trên macOS).

## Phạm vi đề xuất

- Thêm locale vào `AppTranslations` (một `Map` mỗi locale), mỗi locale đủ 11 key; `test/core/app_translations_test.dart` đã ép parity key nên thiếu key là đỏ ngay.
- Kiểm: font Baloo2 có phủ glyph không (Thái, Nhật có thể thiếu: fallback font hệ thống, cần kiểm tra overflow bằng `pseudo_locale`/text scale), RTL không cần ở nhóm này.
- Không thêm ngôn ngữ nào chưa có người duyệt; ghi rõ trạng thái duyệt từng locale.

## Câu hỏi mở

Danh sách ngôn ngữ ưu tiên và ai duyệt bản dịch. Có thể bắt đầu với 1 ngôn ngữ (es) để đo chi phí trước khi mở rộng.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt danh sách ngôn ngữ bản đầu và NGƯỜI DUYỆT bản dịch với owner; đề xuất bắt đầu 1 ngôn ngữ (es) để đo chi phí. Không thêm ngôn ngữ chưa có người duyệt.
- [x] 2. Thêm một `Map` locale đủ 11 key (và key mới từ FEAT-232 nếu đã vào); `flutter test test/core/app_translations_test.dart` (parity) phải pass.
- [x] 3. Kiểm glyph Baloo2 cho ngôn ngữ đó (nhất là th, ja): chạy `pseudo_locale`/text scale 2.0 trên các màn example, ghi font fallback và tràn nếu có.
- [x] 4. Golden theo locale: nếu thêm baseline, sinh bằng workflow `regenerate-goldens.yml` trên Linux, chỉ chép PNG thay đổi, KHÔNG sinh trên macOS.
- [x] 5. Cập nhật `AppTranslations.supported`, README/CHANGELOG (**Behavior change** nếu `LocaleService` cần nhận biết locale mới); `LocaleService` vẫn mặc định English (BUG-94).
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate; ghi trạng thái duyệt từng locale, chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Mỗi locale mới đủ key (parity test pass).
- [x] Có người duyệt được ghi tên/vai trò hoặc locale được đánh dấu "chưa duyệt".
- [x] Máy mới vẫn mở bằng English.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/app_translations_test.dart test/core/locale_service_test.dart`

## Kết quả thực hiện

- Quyết định của owner: làm cả 5 ngôn ngữ (es, pt-BR, id, th, ja), ghi "chưa duyệt". Không có người duyệt nào được chỉ định.
- Số liệu thật: file có 219 key (không phải 11 như mô tả cũ), nên thêm 5 x 219 chuỗi. Bản dịch do máy viết (5 tác tử dịch song song), tôi tự kiểm: đủ key, không thừa key, không chuỗi rỗng, placeholder `@x`/`{x}` khớp từng chuỗi (ngoại lệ ban đầu của ja `rel_minutes/hours/days` chỉ là khoảng trắng, tập placeholder vẫn khớp; test parity đạt).
- `AppTranslations.supported` có 7 locale; `pt` là tiếng Bồ Đào Nha Brazil. Máy mới vẫn mở bằng English (không đổi `LocaleService`, test cũ đạt).
- Test: parity key, parity placeholder, không giá trị rỗng, `supported` khớp đúng các bản dịch. 7 mutation (thiếu key es, `supported` thừa locale, thiếu locale, mất placeholder pt, đổi tên placeholder id, giá trị th rỗng, thiếu key ja) đều bị bắt.
- Test `example/test/locale_layout_sweep_test.dart` (21 case: 3 màn x 7 ngôn ngữ, 568x320, chữ 2x): kiểm bản dịch đúng được nạp (đổi sang locale sai thì 18 case đỏ) và không có lỗi framework. KHÔNG chứng minh tràn chữ: ở 5x chữ vẫn không tràn vì màn hình cuộn được, nên đây chỉ là smoke test.
- Glyph (đo bằng fontTools trên `asset/fonts/Baloo2.ttf`): es/pt/id chỉ thiếu emoji; th thiếu 56 chữ Thái trên 127 ký tự; ja thiếu 287 trên 358 ký tự. Trên máy thật th/ja dùng font hệ thống, flutter_test dùng font thử nên không đo được kích thước thật. CHƯA kiểm trên thiết bị; cần kiểm trước khi phát hành th/ja.
- Chưa làm: golden theo locale (không thêm baseline mới, widget không đổi); không có người bản ngữ duyệt cả 5 ngôn ngữ.
- Điểm tác tử dịch tự báo chưa chắc: `match3_unlocked` ("Open @level/5" dịch là "đã mở/ปลดล็อก"), `showcase_reminder_set_minutes` giữ token `@secondss` như bản gốc (có vẻ lỗi gõ ở bản gốc), một số chuỗi debug của cookbook giữ tiếng Anh.
- Cổng: analyze sạch, 4612 test gốc + 505 test example đạt, api check unchanged, dartdoc coverage, 5 tool quality-gate đạt.
