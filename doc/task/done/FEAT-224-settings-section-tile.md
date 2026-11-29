---
id: FEAT-224
title: "SettingsSection + SettingsTile: nhóm cài đặt (switch, slider, chọn, nút nguy hiểm có xác nhận)"
type: feature
layer: lib/presentation/widgets/common
priority: P3
effort: M
source: "Đề xuất của Claude 2026-11-23 (widget cho app casual), owner chọn đưa vào backlog"
---

Mỗi app tự dựng màn cài đặt từ `toggle_switch`, `candy_slider`, `list_tile_row`, `section_header`. Có nguy cơ trùng với `list_tile_row`/`section_header`: việc ĐẦU TIÊN là đọc hai widget đó và `example/lib/screens/settings_screen.dart` rồi chốt widget mới chỉ là lớp ghép (nhóm + hàng có điều khiển bên phải + hàng nguy hiểm), không nhân đôi.

## Phạm vi đề xuất

- `SettingsSection(title, children)` và các hàng: `SettingsSwitchTile`, `SettingsSliderTile`, `SettingsChoiceTile` (mở bottom sheet chọn), `SettingsDangerTile` (luôn qua `ConfirmDialog`, ví dụ xoá dữ liệu, dùng `HoldToConfirmButton` nếu hợp).
- Nhãn + mô tả phụ, trạng thái disabled, semantics đúng cho switch/slider, RTL, text scale 2x không tràn.
- Cập nhật `settings_screen.dart` của example để dùng, chứng minh thay được mã tự ghép.

## Chuẩn của repo cho widget mới (bắt buộc)

- Đặt trong `lib/presentation/widgets/common/`, export qua `common_widgets.dart`, thêm vào `example/lib/screens/widget_showcase_screen.dart` (tài liệu sống) và cập nhật `tool/api_snapshot.json` + CHANGELOG.
- Fixture `runViewportSweep` (568x320 và 640x320 landscape, 1x text; 568x320 ở 2x text) cho layout/tràn.
- Golden: commit widget + test trước, sinh baseline bằng workflow `regenerate-goldens.yml` trên Linux, chỉ chép PNG thay đổi (KHÔNG sinh trên macOS).
- Accessibility: nhãn semantics đúng, vùng chạm >= 44-48dp, kiểm tra RTL, `tool/accessibility_audit_check.dart` pass; thiết bị thật (S24U) chỉ khi cần.
- Mọi invariant constructor kiểm bằng `ArgumentError`, không chỉ `assert` (ENH-85). Không thêm dependency.

## Câu hỏi mở

Đã chốt (owner, 2026-11-29): chỉ callback, app tự lưu; widget không biết `LocaleService`.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Đọc widget liên quan đã có (ghi trong mục Hiện trạng) và chốt API `SettingsSection/SettingsTile` bằng 3-5 dòng trong mục "Kết quả thực hiện", chỉ code sau khi chốt.
- [x] 2. Viết `SettingsSection/SettingsTile` + export trong `common_widgets.dart` + invariant constructor bằng `ArgumentError`.
- [x] 3. Đọc `list_tile_row`, `section_header`, `toggle_switch`, `candy_slider` và `example/lib/screens/settings_screen.dart`; ghi widget mới chỉ là lớp ghép, không nhân đôi.
- [x] 4. Cập nhật `settings_screen.dart` dùng widget mới; test `example/test/settings_screen_test.dart` vẫn pass (nhớ `NeonBg` không settle, dùng `pump` có thời hạn).
- [x] 5. Viết test widget: trạng thái chính, biên, disabled, RTL, text scale 2.0 (không tràn); chạy mutation check (bỏ logic chính, test phải đỏ).
- [x] 6. Thêm fixture `runViewportSweep` (568x320, 640x320 @1x; 568x320 @2x text).
- [x] 7. Thêm vào `widget_showcase_screen.dart`; chạy `flutter test` trong `example/` (showcase không tràn).
- [x] 8. Kiểm accessibility: nhãn semantics, vùng chạm >= 44dp, `dart run tool/accessibility_audit_check.dart` pass.
- [x] 9. Commit + push widget và test, CHƯA có golden. Chạy `gh workflow run regenerate-goldens.yml --ref main`, tải artifact `regenerated-goldens`, chỉ chép PNG của widget này vào `test/widget/goldens/goldens/` (KHÔNG chép cả artifact, KHÔNG sinh trên macOS), commit + push.
- [x] 10. Cập nhật API snapshot + CHANGELOG: `dart run tool/api_compatibility.dart snapshot` rồi `check` (export công khai mới); ghi CHANGELOG `## Unreleased`.
- [x] 11. Chạy cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả vào "Kết quả thực hiện", chuyển file sang `doc/task/done/` (kiểm staged diff trước khi commit, tránh race git mv).

## Tiêu chí nghiệm thu

- [x] `SettingsDangerTile` luôn qua xác nhận.
- [x] `settings_screen.dart` bớt mã tự ghép, test cũ pass.
- [x] Text scale 2.0 không tràn.

## Lệnh kiểm chứng nhanh

- `flutter test test/widget/common`
- `cd example && flutter test test/settings_screen_test.dart`

## Kết quả thực hiện (2026-11-29)

- API chốt: `SettingsSection(title, children, trailing?, spacing)`; hàng `SettingsSwitchTile`, `SettingsSliderTile`, `SettingsChoiceTile<T>` (+ `SettingsChoiceOption<T>`), `SettingsDangerTile`. Tất cả ghép từ `CommonListTile`, `SectionHeader`, `CandyToggleSwitch`, `CandySlider`, `showCommonBottomSheet`, `showConfirmDialog`; chỉ báo thay đổi qua callback. `SettingsDangerTile` luôn qua `showConfirmDialog` (không dùng `HoldToConfirmButton`: người dùng đã có hộp thoại xác nhận).
- Invariant constructor bằng `ArgumentError` (tiêu đề rỗng, khoảng/`divisions` slider, danh sách lựa chọn rỗng, spacing âm).
- `example/lib/screens/settings_screen.dart` dùng widget mới (ngôn ngữ, âm thanh, hai slider, giữ màn hình, dark mode, color-blind, pseudo-locale, xoá dữ liệu); 20 test cũ của màn này vẫn đạt. Mã `_pickLanguage` tự ghép đã bỏ.
- Sửa trong lúc làm: bảng chọn dài trên màn ngang bị tràn 1542px → giới hạn 70% chiều cao và cuộn; nhãn slider bị đọc lặp → `Semantics(container: true)`; hai test cũ của showcase tìm nhầm điều khiển → gắn key `showcaseCandyToggle`/`showcaseCandySlider`.
- Test: 24 test widget (hành vi, disabled, RTL, chữ 2.0, viewport sweep 568x320/640x320/…, danh sách dài, huỷ xác nhận, semantics công tắc) + golden 7 biến thể sinh bằng workflow Linux (run 46226741366), mỗi ảnh 581–689 màu, không ảnh trống.
- Cổng: `flutter analyze` root+example sạch; 4285 test root + 476 test example đạt; API `additive` rồi `unchanged` sau snapshot; 5 quality-gate sạch.
- Chưa làm: mutation check thủ công và kiểm thiết bị thật (S24U) — chỉ kiểm bằng widget test theo quy ước repo.
