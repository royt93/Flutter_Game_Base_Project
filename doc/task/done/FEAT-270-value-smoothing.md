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

- [x] Chốt API, biên và câu hỏi mở; nếu còn nhiều hướng đáng kể, hỏi owner trước khi code.
- [x] Viết test trước và xác nhận đỏ; tính giá trị kỳ vọng độc lập; triển khai tối thiểu.
- [x] `ArgumentError` cho cấu hình sai từ caller; `SdkFailure.validation` cho dữ liệu runtime không tin cậy; `restore` không bao giờ ném.
- [x] Mutation check: baseline xanh; timeout từng mutant và kill cả nhóm tiến trình; không chạy mutant gây vòng lặp vô hạn; stage nguồn trước; giải thích mọi survivor.
- [x] Export, snapshot/check API, CHANGELOG (tiếng Anh) trong `## Unreleased`, dartdoc (tiếng Anh).
- [x] Analyze, test gốc, 5 quality gate; ghi kết quả thật rồi chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Biên và hợp đồng lỗi trong Phạm vi đều có test; giá trị kỳ vọng đối chiếu độc lập.
- [x] Dữ liệu không tin cậy không làm hỏng trạng thái hay treo; `restore` không bao giờ ném.
- [x] Mọi API công khai có dartdoc (tiếng Anh) nêu giới hạn và điều không hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/value_smoothing_test.dart`

## Kết quả thực hiện

- Câu hỏi mở đã chốt qua AskUserQuestion: dữ liệu sai (NaN, vô cực, thời gian âm) báo `ArgumentError`, không kẹp; chỉ số thực, hai chiều dùng hai bộ riêng.
- API: `MovingAverage(window)` (`add`, `value`, `isFull`, `reset`) và `SmoothDamp({smoothTime = 0.3})` (`update`, `velocity`, `reset`). Trung bình trượt tính lại từ cửa sổ hiện tại bằng cộng bù có chia tỉ lệ, nên không trôi sai số và không tràn khi mẫu cỡ `double.maxFinite`. Giảm chấn dùng nghiệm giải tích tới hạn, không chia bước: khoảng thời gian rất lớn hội tụ thẳng về đích, bước nhỏ ghép lại cho cùng kết quả.
- Không vượt đích: giá trị bị kẹp vào đoạn [hiện tại, đích] và vận tốc bị xoá khi kẹp, kể cả khi caller đổi đích giữa chừng. Bước không biểu diễn được trong double hữu hạn ném `ArgumentError` và không đổi vận tốc.
- Test: 14 case: giá trị tính tay, đối chiếu mô phỏng tích phân bước nhỏ viết riêng, cửa sổ 1 và 1024, 10000 mẫu cỡ 1e100 rồi mẫu nhỏ, hội tụ hai chiều không vượt đích, thời gian 0, rất nhỏ, rất lớn, đầu vào sai, reset.
- Kiểm tra mutant: 26 mutant, lượt đầu 4 sống sót (kiểm tra hữu hạn của hai đối số khi thời gian bằng 0 hoặc rất lớn, nhánh thời gian 0, vận tốc tại đích). Bổ sung test, chạy lại còn 1: `current == target` trong nhánh sớm, tương đương vì bước kẹp đã cho cùng kết quả và xoá vận tốc, nên đã xoá điều kiện thừa. Không chạy lại mutant sau khi xoá, rủi ro thấp vì test hành vi đã đạt.
- Giới hạn: một chiều, không có ticker, không chia nhỏ khung hình; `smoothTime` là thời gian đáp ứng chứ không phải hạn chót tới đích.
- Cổng cuối: analyze sạch; 5603 test gốc, 573 test example đạt; API check, dartdoc, 5 quality gate đạt.

