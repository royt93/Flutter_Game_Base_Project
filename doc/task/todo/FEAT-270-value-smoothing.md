---
id: FEAT-270
title: "Làm mượt giá trị cho HUD: trung bình trượt và bộ giảm chấn tới giá trị đích"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `CurrencyCounter` (số chạy), `PerformanceTierService` (theo dõi FPS với ngưỡng trễ) và các đường cong Bézier. Chưa có bộ làm mượt dùng chung thuần Dart.

## Rủi ro đã nêu

Trùng một phần với `CurrencyCounter` và bộ theo dõi FPS. Chỉ làm hai hàm nhỏ có trạng thái, truyền thời gian vào, không đụng widget; nếu thấy chỉ để dùng riêng cho một màn hình thì đóng task.

## Phạm vi đề xuất

- `MovingAverage(window)` cộng dồn tối đa `window` mẫu gần nhất (có `add`, `value`, `isFull`, `reset`), tính đúng không trôi sai số khi chạy rất lâu.
- `SmoothDamp` (giảm chấn tới đích): `update(current, target, deltaSeconds)` trả giá trị mới và giữ vận tốc, không vượt quá đích, ổn định khi `deltaSeconds` rất nhỏ hoặc rất lớn.
- Giá trị NaN, vô cực, `deltaSeconds` âm hoặc quá lớn là `ArgumentError` (lỗi lập trình) hoặc bị kẹp, chốt khi làm.
- Test: giá trị tính tay, so với mô phỏng tích phân chi tiết viết riêng, hội tụ về đích, không dao động quá đích khi giảm chấn tới hạn, `window` 1, cửa sổ lớn.

## Câu hỏi mở

Có cần bản cho Offset hai chiều không? Đề xuất: chỉ số thực; game tự dùng hai bộ cho x và y.

## Các bước

- [ ] Chốt API, biên và câu hỏi mở; nếu còn nhiều hướng đáng kể, hỏi owner trước khi code.
- [ ] Viết test trước và xác nhận đỏ; tính giá trị kỳ vọng độc lập; triển khai tối thiểu.
- [ ] `ArgumentError` cho cấu hình sai từ caller; `SdkFailure.validation` cho dữ liệu runtime không tin cậy; `restore` không bao giờ ném.
- [ ] Mutation check: baseline xanh; timeout từng mutant và kill cả nhóm tiến trình; không chạy mutant gây vòng lặp vô hạn; stage nguồn trước; giải thích mọi survivor.
- [ ] Export, snapshot/check API, CHANGELOG (tiếng Anh) trong `## Unreleased`, dartdoc (tiếng Anh).
- [ ] Analyze, test gốc, 5 quality gate; ghi kết quả thật rồi chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Biên và hợp đồng lỗi trong Phạm vi đều có test; giá trị kỳ vọng đối chiếu độc lập.
- [ ] Dữ liệu không tin cậy không làm hỏng trạng thái hay treo; `restore` không bao giờ ném.
- [ ] Mọi API công khai có dartdoc (tiếng Anh) nêu giới hạn và điều không hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/value_smoothing_test.dart`
