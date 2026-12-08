---
id: FEAT-217
title: "Máy trạng thái nhỏ (FSM) cho AI kẻ địch và flow màn chơi: cần ranh giới rõ với GameSessionController"
type: feature
layer: lib/core
priority: P4
effort: M
source: "Đề xuất của Claude 2026-11-23, owner chọn đưa vào backlog (đề xuất có rủi ro trùng, đã nêu)"
---

Kit chỉ có `GameSessionController` (phase của một phiên: loading/ready/playing/paused/won/lost). Không có FSM tổng quát (quét `lib`: không có StateMachine) cho AI kẻ địch, boss, tutorial.

## Rủi ro đã nêu khi đề xuất

Dễ trùng `GameSessionController`. Phải chốt ranh giới trước khi code: `GameSessionController` giữ nguyên là nguồn sự thật cho PHASE phiên; FSM mới là kiểu chung cho trạng thái CỤC BỘ của một thực thể. Không để FSM thay thế hay bọc nó.

## Phạm vi đề xuất

- `StateMachine<S, E>` thuần Dart: bảng chuyển (S, E) -> S, hook `onEnter/onExit`, điều kiện chuyển (guard), trạng thái không hợp lệ ném `StateError` rõ ràng ở biên cấu hình (kiểm lúc dựng, không ở runtime), có thể `fromJson` cho save.
- Test: chuyển hợp lệ/không hợp lệ, guard, thứ tự enter/exit, bảng thiếu trạng thái đích bị từ chối lúc dựng; mutation check.

## Câu hỏi mở

Có cần phân cấp (hierarchical) hay chỉ phẳng ở bản đầu. Đề xuất: phẳng.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API `StateMachine<S, E>` (chữ ký, lỗi, biên) trong "Kết quả thực hiện"; trả lời các "Câu hỏi mở" (nếu chưa có owner trả lời, dùng "Đề xuất" ghi trong task và nêu rõ).
- [x] 2. Viết test TRƯỚC (đỏ) cho các trường hợp biên liệt kê trong Phạm vi, rồi viết cài đặt thuần Dart (không import Flutter).
- [x] 3. Viết một đoạn "Ranh giới với GameSessionController" vào dartdoc: `GameSessionController` vẫn là nguồn sự thật phase phiên, FSM là trạng thái cục bộ của thực thể; không bọc, không thay thế.
- [x] 4. Bảng chuyển kiểm lúc dựng: trạng thái đích thiếu bị từ chối ngay (không để lỗi lúc chạy); test thứ tự `onExit` -> chuyển -> `onEnter`, guard chặn chuyển.
- [x] 5. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 6. Mutation check: phá logic chính, test phải đỏ, rồi khôi phục (dùng python/Edit, không dùng sed trên macOS).
- [x] 7. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check` (export công khai mới); ghi CHANGELOG `## Unreleased`.
- [x] 8. Chạy cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả, chuyển file sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Bảng chuyển sai bị từ chối lúc dựng.
- [x] Không import hay sửa `GameSessionController`.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils test/core/game_session_controller_test.dart`

## Kết quả thực hiện

- API: `StateMachine<S extends Enum, E extends Enum>({states, initial, transitions, onEnter, onExit})`, `StateTransition<S, E>(from, event, to, guard?)`, `fire(event) -> bool`, `can(event)`, `state`, `toJson()`, `restore(json) -> SdkResult<void>`. Ranh giới: `GameSessionController` giữ nguyên là nguồn sự thật của PHASE phiên; lớp này chỉ cho trạng thái cục bộ của một thực thể. Không sửa file `GameSessionController`.
- Quyết định owner: `restore` chỉ đặt trạng thái, KHÔNG chạy hook (nạp save không phát lại âm thanh hay spawn).
- Đổi tên: lúc đầu đặt `Transition`, nhưng `analyze` báo trùng tên với `Transition` của GetX trong `example/lib/main.dart` (ambiguous_import). Đổi thành `StateTransition` trước khi đẩy.
- Bảng chuyển sai bị từ chối lúc dựng (`ArgumentError`): danh sách rỗng hoặc lặp, trạng thái đầu/đích/hook không thuộc danh sách, và chuyển vô hiệu (bị một chuyển không guard đứng trước che). Một sự kiện không có chuyển phù hợp trả `false`, không ném lỗi, để code AI bắn sự kiện thoải mái. Guard được tính lại mỗi lần bắn; chuyển đầu tiên có guard đạt sẽ thắng.
- Thứ tự: `onExit` của trạng thái cũ, đổi trạng thái, `onEnter` của trạng thái mới; chuyển về chính nó chạy cả hai; trạng thái đầu không chạy `onEnter`. Gọi `fire` từ trong guard/hook ném `StateError` rõ ràng và máy vẫn dùng được sau đó. `onExit` ném lỗi thì giữ nguyên trạng thái; `onEnter` ném lỗi thì đã chuyển.
- Test: 32 case. Mutation: 34 thay đổi được chạy; 6 sống sót ở lượt đầu (kiểm tra danh sách rỗng, lặp, trạng thái đầu, `can()` không trả cờ busy, kiểm kiểu của `restore`) vì test chỉ kiểm "có ném" mà không kiểm lý do; đã siết test theo nội dung lỗi và thêm 2 test cho `can()`, chạy lại các thay đổi đó đều bị bắt. Một thay đổi ("restore bỏ qua danh sách trạng thái") tôi bỏ qua vì cấu trúc tương đương, không phải kết quả kiểm chứng.
- Giới hạn: không có trạng thái phân cấp/song song, không có hàng đợi sự kiện (chủ ý, theo phạm vi task).

