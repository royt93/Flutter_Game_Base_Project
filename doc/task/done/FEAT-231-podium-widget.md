---
id: FEAT-231
title: "PodiumWidget: bục top-3 bảng xếp hạng có avatar, tên, điểm, hiệu ứng lên bục"
type: feature
layer: lib/presentation/widgets/common
priority: P4
effort: M
source: "Đề xuất của Claude 2026-11-23, owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm (bằng đọc code)

`LeaderboardList` + `LeaderboardEntry(rank, name, score, avatar, highlighted, onTap)` là danh sách PHẲNG; `TieredLeaderboardRow` là một hàng có tier/zone; `CommunityLeaderboardCard` là thẻ cộng đồng. Không widget nào là bục vinh danh. Task này tái dùng `LeaderboardEntry` làm kiểu dữ liệu để không nhân đôi mô hình.

## Phạm vi đề xuất

- `PodiumWidget(entries)` lấy 3 mục đầu theo `rank` (ba bục cao khác nhau: 2-1-3), avatar, tên, điểm; hiệu ứng lên bục tôn trọng reduced motion.
- Trường hợp biên phải chốt và có test: 0, 1, 2 mục (bục trống hiển thị trạng thái rỗng, không ném), điểm bằng nhau (giữ thứ tự `rank` đầu vào, không tự xếp lại), tên rất dài (cắt, không tràn), `entries` > 3 (chỉ lấy 3).
- Semantics: đọc "hạng 1: <tên>, <điểm>" theo thứ tự hạng (không theo thứ tự trái-phải trực quan 2-1-3).
- RTL: thứ tự 2-1-3 đối xứng nên không đổi, nhưng kiểm lại.

## Chuẩn của repo cho widget mới (bắt buộc)

- Đặt trong `lib/presentation/widgets/common/`, export qua `common_widgets.dart`, thêm vào `example/lib/screens/widget_showcase_screen.dart` (tài liệu sống) và cập nhật `tool/api_snapshot.json` + CHANGELOG.
- Fixture `runViewportSweep` (568x320 và 640x320 landscape, 1x text; 568x320 ở 2x text) cho layout/tràn.
- Golden: commit widget + test trước, sinh baseline bằng workflow `regenerate-goldens.yml` trên Linux, chỉ chép PNG thay đổi (KHÔNG sinh trên macOS).
- Accessibility: nhãn semantics đúng, vùng chạm >= 44-48dp, kiểm tra RTL, `tool/accessibility_audit_check.dart` pass.
- Mọi invariant constructor kiểm bằng `ArgumentError`, không chỉ `assert` (ENH-85). Không thêm dependency.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Đọc widget liên quan đã có (ghi trong mục Hiện trạng) và chốt API `PodiumWidget` bằng 3-5 dòng trong mục "Kết quả thực hiện", chỉ code sau khi chốt.
- [x] 2. Viết `PodiumWidget` + export trong `common_widgets.dart` + invariant constructor bằng `ArgumentError`.
- [x] 3. Tái dùng `LeaderboardEntry` (không tạo kiểu mới). Test 0/1/2/3/>3 mục, điểm bằng nhau giữ thứ tự `rank` đầu vào, tên rất dài bị cắt.
- [x] 4. Viết test widget: trạng thái chính, biên, disabled, RTL, text scale 2.0 (không tràn); chạy mutation check (bỏ logic chính, test phải đỏ).
- [x] 5. Thêm fixture `runViewportSweep` (568x320, 640x320 @1x; 568x320 @2x text).
- [x] 6. Thêm vào `widget_showcase_screen.dart`; chạy `flutter test` trong `example/` (showcase không tràn).
- [x] 7. Kiểm accessibility: nhãn semantics, vùng chạm >= 44dp, `dart run tool/accessibility_audit_check.dart` pass.
- [x] 8. Commit + push widget và test, CHƯA có golden. Chạy `gh workflow run regenerate-goldens.yml --ref main`, tải artifact `regenerated-goldens`, chỉ chép PNG của widget này vào `test/widget/goldens/goldens/` (KHÔNG chép cả artifact, KHÔNG sinh trên macOS), commit + push.
- [x] 9. Cập nhật API snapshot + CHANGELOG: `dart run tool/api_compatibility.dart snapshot` rồi `check` (export công khai mới); ghi CHANGELOG `## Unreleased`.
- [x] 10. Chạy cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả vào "Kết quả thực hiện", chuyển file sang `doc/task/done/` (kiểm staged diff trước khi commit, tránh race git mv).

## Tiêu chí nghiệm thu

- [x] 0-2 mục hiển thị bục trống, không ném.
- [x] Semantics đọc theo thứ tự hạng, không theo thứ tự trái-phải 2-1-3.

## Lệnh kiểm chứng nhanh

- `flutter test test/widget/common`

## Kết quả thực hiện

- API: `PodiumWidget({required entries})` dùng lại `LeaderboardEntry`; hiển thị 3 mục đầu theo thứ tự đưa vào (không sắp xếp lại), thứ tự trực quan 2-1-3, RTL đảo trái-phải và hạng 1 ở giữa. 0-2 mục: bục trống hiển thị dấu gạch, không ném lỗi. Điểm bằng nhau giữ thứ tự đầu vào.
- Quyết định owner: có hiệu ứng nảy và ánh vàng cho hạng 1. Cột mọc lên trong 0.7 đầu của 900ms, sau đó hạng 1 nảy lên và có ánh vàng khi xong; giảm chuyển động hiện bục hoàn chỉnh ngay, không nảy.
- Semantics: mỗi chỗ có người đọc "Rank N, tên, điểm" theo `sortKey` hạng 1-2-3 (không theo thứ tự 2-1-3 trên màn hình); chỗ trống không đọc gì. Tên dài cắt một dòng.
- Khi viết test, bản đầu `take(3)` dư (mutation "take 3 -> 4" sống sót vì `at()` chỉ đọc 3 vị trí đầu), nên bỏ dòng đó. Hai mutation khác sống sót (chỗ trống vẫn đọc, ánh vàng bỏ) nên đã thêm hai test.
- Test: 18 case widget + 1 test demo showcase; mutation 15 thay đổi đều bị bắt.
- Golden: `batch_k_podium_golden_test.dart` (đủ 3 mục và 1 mục), 14 ảnh Linux. Lần chạy đầu thất bại vì khung 390x260 làm bục tràn 3px ở chữ 2x, và ảnh đầu tiên chụp lúc bục chưa mọc xong nên tôi bỏ ảnh đó, thêm bước chờ hết hiệu ứng và tăng khung lên 340px.
- Giới hạn: chỉ nhìn thấy ánh vàng trên ảnh nền sáng, chưa kiểm trên thiết bị thật.

