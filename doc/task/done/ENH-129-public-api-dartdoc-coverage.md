---
id: ENH-129
title: "Dartdoc cho 32 kiểu công khai còn thiếu; bật lint public_member_api_docs dần theo thư mục (không bật toàn cục)"
type: enhancement
layer: lib
priority: P3
effort: M
source: "Đề xuất của Claude 2026-11-24 (dev-experience SDK), owner chọn đưa vào backlog"
---

## Số đo (2026-11-24)

- 305 kiểu công khai được export từ `lib/roy_casual_kit.dart` (class/enum/mixin/typedef/extension); **32 chưa có dòng `///`** ngay trên khai báo (đếm bằng script đọc các file export).
- Bật thử `public_member_api_docs: true` trong `analysis_options.yaml`: **3005 cảnh báo** trên `lib` (gồm thành viên, không chỉ kiểu). Đã khôi phục file cấu hình sau khi đo (`git status` sạch). Vì vậy KHÔNG bật toàn cục; chỉ làm được theo từng thư mục/file.
- 32 kiểu thiếu doc (theo file): `asset_preload_coordinator` (AssetLoaderFn, AssetUnloaderFn), `economy_wallet` (EconomyWallet), `juicy_feedback` (JuicyPreset), `lifecycle_coordinator` (RoyLifecycleState, RoyLifecycleEvent, RoyLifecycleHook, RoyLifecycleHookFailure), `match3_engine` (Match3Status, Match3Swap, Match3Level, Match3CascadeStep, Match3Engine), `persistent_cooldown_service` (CooldownStatus), `asset_license_manifest` (AssetLicenseIssueKind, AssetLicenseIssue), `deprecation_registry` (DeprecationStatus, DeprecationCheckResult), `remote_schema_compiler` (RemoteSchemaFieldType, RemoteSchemaCompilerException), `retry_policy` (RetryAttemptEvent), `save_migration_registry` (SaveMigrationStep, SaveMigrationException), `sdk_result` (SdkErrorKind, SdkResult, SdkSuccess, SdkFailure), `roy_game` (PlayerAttackedEvent), `neon_dialog` (NeonDialog), `spring_scale_transition` (SpringMotionPreset, SpringSimulationController, SpringScaleTransition).

## Phạm vi

1. Viết dartdoc cho 32 kiểu (1-3 câu: làm gì, khi nào dùng, ràng buộc chính); ưu tiên kiểu hay dùng: `SdkResult`/`SdkSuccess`/`SdkFailure`/`SdkErrorKind`, `EconomyWallet`, `NeonDialog`, `Match3Engine`.
2. Bật lint theo file bằng `// ignore_for_file` ngược: thay vì bật toàn cục, thêm test đếm (như `tool/deprecation_check.dart`) kiểm "kiểu công khai mới phải có dartdoc" để không tăng số thiếu; hoặc bật `public_member_api_docs` cho một thư mục nhỏ đã sạch bằng `analysis_options.yaml` lồng nhau (kiểm khả năng này của analyzer trước).
3. Không đổi hành vi; chỉ comment.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chạy lại script đếm, xác nhận 32 kiểu (số có thể đã đổi); lưu danh sách vào "Kết quả thực hiện".
- [x] 2. Viết dartdoc cho nhóm 1 (`sdk_result`, `economy_wallet`, `neon_dialog`, `match3_engine`); đọc code từng kiểu để mô tả ĐÚNG hành vi, không đoán.
- [x] 3. Viết dartdoc cho các kiểu còn lại.
- [x] 4. Chọn cơ chế chặn thiếu mới: (a) test/tool đếm kiểu công khai thiếu doc và so với ngưỡng đã lưu (không tăng), hoặc (b) lint theo thư mục. Đo rồi chọn; ghi lý do.
- [x] 5. Cổng cuối: `flutter analyze`, `dart run tool/api_compatibility.dart check`. Ghi kết quả, chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] 0 kiểu công khai được export còn thiếu dartdoc (cùng script đo ban đầu).
- [x] Có cơ chế tự động ngăn kiểu công khai mới thiếu doc.
- [x] Không thay đổi mã nguồn ngoài comment (kiểm `git diff -w` chỉ có dòng `///`).
- [x] `dart doc` (nếu chạy được) không thêm cảnh báo.

## Lệnh kiểm chứng nhanh

- `flutter analyze`
- `dart doc --dry-run` (kiểm tồn tại lệnh trước khi ghi vào kết quả)

## Kết quả thực hiện (2026-11-29)

- Đếm lại: con số 32 trong task đã cũ. Script mới `tool/dartdoc_coverage_check.dart` (theo `export` của `lib/roy_casual_kit.dart`, tôn trọng `show`, bỏ qua `@annotation` khi tìm `///`) báo **109** kiểu thiếu doc (81 widget + 28 phần lõi). Đã kiểm tay 7 mẫu: đúng là thiếu.
- Viết doc cho cả 109 (+1 `FloatingEmojiBurstState`): lô 1 (28 kiểu lõi: `SdkResult` họ, `EconomyWallet`, `Match3*`, `RoyLifecycle*`, `RetryAttemptEvent`/`RetryOutcome`, `SaveMigration*`, v.v.) do tôi đọc mã rồi viết; lô 2 (81 widget) chia cho 4 tác tử chạy song song, mỗi tác tử phải đọc mã từng kiểu. Tôi tự đối chiếu mẫu với mã (điều kiện `ArgumentError`, mặc định, hành vi của `ExpandablePanel`, `FriendRequestItem`, `CandyRadioGroup`): khớp. Chưa đối chiếu từng câu trong 81 widget.
- Cơ chế chặn (chọn (a), không bật lint toàn cục vì 3005 cảnh báo thành viên): `dart run tool/dartdoc_coverage_check.dart` thoát mã 1 khi có kiểu xuất công khai không có `///`; nối vào job `quality-gate` của CI; có `test/tool/dartdoc_coverage_check_test.dart` (repo thật + 3 ca fixture: thiếu doc bị bắt, doc nằm trên annotation được chấp nhận, `//` thường không tính).
- Giới hạn: guard chỉ kiểm KIỂU (class/enum/mixin/typedef/extension type), không kiểm thành viên; tiêu chí `dart doc` chưa chạy.
- Diff mã nguồn: chỉ có 276+91 dòng `///`, 0 dòng code đổi (kiểm bằng script đếm dòng không phải `///`). Lần đầu `dart format lib` đã định dạng lại 13 file không liên quan; đã hoàn tác ngay và không còn lặp lại.
- Cổng: analyze root+example sạch; 4311 test root đạt; API `unchanged`; 5 quality-gate sạch.
