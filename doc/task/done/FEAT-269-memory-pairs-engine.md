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

- `flutter test test/core/utils/memory_pairs_engine_test.dart`

## Kết quả thực hiện

- Câu hỏi mở chốt theo đề xuất: lật thẻ thứ ba khi có cặp lệch đang chờ thì bỏ qua (`ignored`), UI gọi `resolveMismatch` lúc muốn úp lại.
- API: `MemoryPairsEngine({pairs, seed})`, `flip(index)` trả `MemoryFlipResult` (`firstOpened`, `matched`, `mismatch`, `ignored`); `resolveMismatch()` úp lại cặp lệch; `stateAt`/`valueAt`; `toJson`/`restore`. `pairs` 2..50, cấu hình sai ném `ArgumentError`; index ngoài bàn trả `SdkFailure.validation` cho flip và `RangeError` cho reader. API công khai có dartdoc.
- Bảng được xáo Fisher-Yates bằng `SeededRandom`; mỗi giá trị xuất hiện đúng hai lần. `valueAt` giấu thẻ úp trong API, nhưng không phải biện pháp bảo mật: seed dựng lại được bàn (đã nêu trong dartdoc và CHANGELOG).
- `restore` không ném và chỉ đổi trạng thái sau khi xác thực toàn bộ save; kiểm cặp khớp đầy đủ, không trùng/out-of-range, tối đa hai thẻ mở, cặp mở không được khớp, `attempts` đúng kiểu và không thấp hơn mức tối thiểu mà bàn chứng minh.
- Giá trị chuẩn: 5 bố cục (2, 8, 50 cặp, seed âm và lớn) tính độc lập bằng Python cài lại `SeededRandom` + Fisher-Yates.
- Test: 20 case gồm biên, mỗi giá trị đúng hai lần trên 40 bàn seed, chuỗi chơi ngẫu nhiên 60 seed so với mô hình riêng, thắng/thua cặp lệch, lưu/khôi phục JSON, các save sai và bảo đảm lỗi không đổi state.
- Kiểm tra mutant: lượt đầu 47 mutant, 4 sống sót: bỏ lượt xáo cuối không làm đổi các bảng đã chọn; kiểm tra độ dài/range cũ chưa bị test cụ thể. Bổ sung seed làm lộ khác biệt; bỏ giới hạn `maxLength` thừa để chỉ kiểm số thẻ mở <=2, và thêm case index 100/save 3 thẻ mở. Chạy lại 7 mutant liên quan: 0 sống sót. Các survivor khác bị bắt; không có mã dư được giữ.
- Cổng cuối: analyze sạch; 5589 test gốc đạt; API check, dartdoc, 5 quality gate đạt. Chưa có UI demo, chưa chạy thiết bị thật.

