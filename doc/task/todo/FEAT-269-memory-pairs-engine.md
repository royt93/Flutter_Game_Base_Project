---
id: FEAT-269
title: "Engine lật thẻ ghép đôi thuần Dart: xếp thẻ có seed, lật, khớp hoặc úp lại, lưu và khôi phục"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Có `CardDeck`, `SeededRandom` và widget `CardFlip3D`. Chưa có luật trò lật thẻ ghép đôi.

## Rủi ro đã nêu

Luật rất nhỏ nên dễ bị xem là ví dụ hơn là thư viện. Chỉ làm đúng trạng thái và quy tắc lượt, không hoạt ảnh, không giao diện, không đồng hồ.

## Phạm vi đề xuất

- `MemoryPairsEngine({pairs, seed})` xếp `2*pairs` thẻ có seed; `flip(index)` trả kết quả (`firstOpened`, `matched`, `mismatch`, `ignored`).
- Hai thẻ lệch phải được úp lại bằng một lệnh rõ ràng (`resolveMismatch`) để giao diện tự chọn thời điểm; trong lúc chờ không được lật thêm.
- Đếm lượt thử, số cặp khớp, trạng thái thắng; thẻ đã khớp hoặc đang mở không lật lại được.
- Giới hạn `pairs` 2..50; `toJson`/`restore` không ném, kiểm tra mỗi giá trị đúng hai thẻ.
- Test: mỗi giá trị xuất hiện đúng hai lần, seed tất định, chuỗi lật hợp lệ và không hợp lệ, thắng khi ghép hết, khôi phục từ lưu hỏng, đối chiếu với mô hình viết riêng.

## Câu hỏi mở

Lật thẻ thứ ba khi đang chờ úp thì bỏ qua hay tự úp thẻ cũ? Đề xuất: bỏ qua (`ignored`), để thời điểm úp do giao diện quyết định.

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

- `flutter test test/core/utils/memory_pairs_engine_test.dart`
