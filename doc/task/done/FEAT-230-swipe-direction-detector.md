---
id: FEAT-230
title: "SwipeDirectionDetector: nhận biết vuốt 4 hướng (ngưỡng khoảng cách/tốc độ), logic thuần Dart + widget bọc"
type: feature
layer: lib/core + lib/presentation/widgets
priority: P3
effort: M
source: "Đề xuất của Claude 2026-11-23, owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm (bằng đọc code)

`SwipeableActionTile` dùng `onHorizontalDragStart/Update/End` chỉ để KÉO MỞ hành động trên một hàng. Kit không có bộ nhận biết vuốt 4 hướng cho game (đổi ô, trượt puzzle, runner). Match-3 Lite trong example chỉ chạm-chọn.

## Chia việc (2 phần, làm lần lượt)

1. **Logic thuần Dart** `SwipeClassifier` (lib/core hoặc utils): nhận điểm đầu/cuối + thời lượng, trả `SwipeDirection?` (up/down/left/right) hoặc `null` nếu dưới ngưỡng. Tham số: `minDistance` > 0, `minVelocity` >= 0, `axisDominance` (tỉ lệ trục chính/phụ, để chéo mơ hồ trả `null`). Validate bằng `ArgumentError` (ENH-85). Test: 4 hướng, chéo mơ hồ, quá ngắn, quá chậm, NaN/vô cực bị từ chối; mutation check.
2. **Widget bọc** `SwipeDirectionDetector(onSwipe, child)` dùng `GestureDetector`/`Listener`, RTL không đảo hướng logic (vuốt trái là trái màn hình; tài liệu ghi rõ), không nuốt cuộn của cha khi nằm trong `ListView` (hoặc tài liệu giới hạn).

## Rủi ro đã nêu

Xung đột với back-swipe của hệ điều hành và cuộn; phải thử trên máy thật (S24U) ít nhất một lần: vuốt từ mép trái không bị mất. Tuỳ chọn: tích hợp vào Match-3 demo (vuốt đổi ô) thay chạm-chọn, nhưng owner nói demo sơ sơ nên để sau.

## Chuẩn của repo cho widget mới (bắt buộc)

- Đặt trong `lib/presentation/widgets/common/`, export qua `common_widgets.dart`, thêm vào `example/lib/screens/widget_showcase_screen.dart` (tài liệu sống) và cập nhật `tool/api_snapshot.json` + CHANGELOG.
- Fixture `runViewportSweep` (568x320 và 640x320 landscape, 1x text; 568x320 ở 2x text) cho layout/tràn.
- Golden: commit widget + test trước, sinh baseline bằng workflow `regenerate-goldens.yml` trên Linux, chỉ chép PNG thay đổi (KHÔNG sinh trên macOS).
- Accessibility: nhãn semantics đúng, vùng chạm >= 44-48dp, kiểm tra RTL, `tool/accessibility_audit_check.dart` pass.
- Mọi invariant constructor kiểm bằng `ArgumentError`, không chỉ `assert` (ENH-85). Không thêm dependency.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Phần 1 (logic): chốt tham số `minDistance`/`minVelocity`/`axisDominance` và giá trị mặc định trong dartdoc.
- [x] 2. Viết test đỏ cho `SwipeClassifier`: 4 hướng, chéo mơ hồ, quá ngắn, quá chậm, NaN/vô cực; rồi cài đặt thuần Dart; `ArgumentError` cho tham số sai.
- [x] 3. Mutation check phần logic.
- [x] 4. Phần 2 (widget): `SwipeDirectionDetector(onSwipe, child)`; ghi rõ vuốt trái = trái màn hình kể cả RTL; test widget bằng `tester.fling/drag`.
- [x] 5. Kiểm trên S24U (chọn theo model, không dùng simulator): vuốt từ mép trái không mất cử chỉ back; vuốt trong `ListView` không phá cuộn. Ghi kết quả; nếu không có máy, ghi rõ chưa kiểm.
- [x] 6. Thêm vào `widget_showcase_screen.dart`, viewport sweep, golden qua workflow (xem Chuẩn widget).
- [x] 7. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check` (export công khai mới); ghi CHANGELOG `## Unreleased`.
- [x] 8. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate; ghi kết quả, chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Phần logic có test host đầy đủ và mutation check.
- [x] Widget không nuốt cuộn của cha trong `ListView` (hoặc tài liệu ghi giới hạn).
- [x] Đã kiểm hoặc ghi rõ CHƯA kiểm back-swipe trên thiết bị.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils test/widget/common`

## Kết quả thực hiện (2026-12-06)

- Logic thuần Dart: `SwipeClassifier({minDistance = 24, minVelocity = 0}).classify(dx, dy, duration)` trả `SwipeDirection?` (up/down/left/right) hoặc null. Vuốt chéo luôn chọn trục dài hơn (owner chốt, khác đề xuất null); hoà đúng 45 độ thì chọn ngang để cùng đầu vào luôn cùng kết quả. `minDistance` > 0 hữu hạn và `minVelocity` >= 0 hữu hạn, sai là `ArgumentError`; NaN/vô cực/`duration` âm trả null, không ném. Thời lượng 0 coi như tức thời (chỉ kiểm khoảng cách).
- Widget `SwipeDirectionDetector(onSwipe, child, minDistance, minVelocity, enabled, behavior)`: dùng `Listener` (không vào đấu trường cử chỉ) nên không cướp chạm/cuộn của con; chỉ theo dõi ngón đầu, ngón thứ hai chạm vào thì huỷ (pinch không là vuốt); huỷ chạm không gọi; mỗi lần chạm tối đa một lần gọi khi nhấc tay. Hướng là hướng màn hình, không đảo ở RTL (đã ghi trong dartdoc). Không báo sau khi widget bị gỡ.
- Lỗi thật phát hiện nhờ test: widget từng báo vuốt dù đã bị gỡ khỏi màn khi nhấc tay; đã sửa bằng kiểm `mounted`.
- Test: 16 test thuần Dart + 27 test widget; mutation check 11 + 10 đột biến, đều bị bắt (2 đột biến ở phần thuần Dart là tương đương, đã chứng minh bằng chạy thật: chia cho 0 ra vô cực, NaN so sánh luôn sai). Test thời gian dùng sự kiện con trỏ thô có đồng hồ bắt đầu sau 0 vì `flutter_test` luôn bắt đầu ở 0.
- Thiết bị: TECNO KJ7 chạy `swipe_whats_new_device_test.dart` đạt, gồm vuốt bốn hướng, chéo, vuốt bắt đầu sát mép trái của hộp, và chạm không tính là vuốt. CHƯA kiểm vuốt bắt đầu ở mép vật lý của màn hình nơi cử chỉ quay lại của hệ điều hành hoạt động (bài kiểm bắt đầu trong hộp của app); rủi ro này của task vẫn mở. Chưa tích hợp vào Match-3 demo (owner nói để sau).
- Cổng: analyze root + example sạch; 4541 test root + 483 test example đạt; API `unchanged` sau snapshot; 5 quality-gate + `dartdoc_coverage_check` sạch. Golden từ workflow Linux (chạy 47612949335).
