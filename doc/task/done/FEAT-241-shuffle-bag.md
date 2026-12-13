---
id: FEAT-241
title: "ShuffleBag<T>: túi xáo không lặp liền kề (chia bài, rơi vật phẩm), seeded, lưu/khôi phục được"
type: feature
layer: lib/core/utils
priority: P4
effort: S
source: "Đề xuất của Claude 2026-12-08 (sau đợt 0.12.0), owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Grep trong `lib`: không có `ShuffleBag`. Có `SeededRandom.shuffle` (xáo một lần), `weightedRandomPick`/`CompiledWeightedTable` (có trọng số, độc lập từng lần) và `PityTable` (đảm bảo cứng sau N lần hụt). Chưa có công cụ 'rút hết túi rồi mới xáo lại' dùng cho chia công bằng.

## Rủi ro đã nêu

Gần `PityTable` và `SfxVariantPicker`. Phải ghi trong dartdoc khi nào dùng cái nào: túi = mỗi phần tử xuất hiện đều trong một vòng; pity = đảm bảo hiếm sau chuỗi hụt; picker = chỉ tránh lặp liền kề. Nếu hoá ra chỉ là tham số của một lớp có sẵn thì dừng và báo owner.

## Phạm vi đề xuất

- `ShuffleBag<T>(List<T> items, {required Random random, bool avoidRepeatAcrossRefill = true})`: `next()` rút lần lượt một vòng đã xáo, hết thì xáo lại; khi xáo lại, phần tử đầu của vòng mới khác phần tử cuối của vòng trước (nếu có từ 2 phần tử khác nhau). Cho phép phần tử trùng giá trị (nhiều bản sao, ví dụ 3 lá bài giống nhau).
- `remaining`, `peekRemaining` (bản sao bất biến), `toJson/restore` (cần `SeededRandom` để khôi phục trạng thái ngẫu nhiên; `restore` trả `SdkResult`, không ném).
- Test: mỗi vòng dùng đúng một lần mỗi phần tử (đếm), không lặp liền kề giữa hai vòng, cùng seed cùng chuỗi, danh sách rỗng là `ArgumentError`, một phần tử luôn trả phần tử đó, lưu giữa vòng rồi tiếp tục cho cùng kết quả.

## Câu hỏi mở

Khi mọi phần tử bằng nhau thì 'không lặp liền kề' là không thể: bỏ qua ràng buộc (không ném). Đề xuất như vậy, ghi trong dartdoc.

## Các bước (mỗi bước một commit, tick khi xong)

- [x] 1. Chốt API (chữ ký, lỗi, biên) trong "Kết quả thực hiện" và trả lời "Câu hỏi mở" (không có owner thì dùng "Đề xuất" và nêu rõ). Hỏi owner nếu có từ hai lựa chọn thiết kế có ý nghĩa.
- [x] 2. Viết test TRƯỚC (đỏ) cho các biên liệt kê trong Phạm vi, rồi cài đặt thuần Dart (không Flutter).
- [x] 3. Invariant constructor/tham số bằng `ArgumentError` (ENH-85); dữ liệu từ nguồn không tin cậy dùng `SdkResult`, không ném (BUG-112).
- [x] 4. Mutation check, chạy từng đột biến có giới hạn thời gian (một đột biến có thể gây vòng lặp vô hạn), baseline phải xanh trước; đột biến sống sót phải được giải thích (thiếu test hay mã thừa).
- [x] 5. Export + `dart run tool/api_compatibility.dart snapshot` rồi `check`; ghi CHANGELOG `## Unreleased`; dartdoc cho mọi kiểu công khai (`tool/dartdoc_coverage_check.dart`).
- [x] 6. Cổng cuối: `flutter analyze`, `flutter test --exclude-tags slow test/widget/common test/core test/tool test/presentation`, `dart run tool/api_compatibility.dart check`, 5 tool quality-gate. Ghi kết quả thật (kể cả mutation sống sót), chuyển sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Trong mỗi vòng, mỗi phần tử xuất hiện đúng số lần của nó (kiểm với danh sách có trùng).
- [x] Không lặp liền kề giữa hai vòng khi có từ 2 giá trị khác nhau.
- [x] Lưu/khôi phục giữa vòng cho cùng chuỗi về sau.
- [x] Dartdoc có đoạn 'khi nào dùng ShuffleBag, PityTable, SfxVariantPicker'.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/shuffle_bag_test.dart`

## Kết quả thực hiện

- API: `ShuffleBag<T>(items, {required Random random})`, `next()`, `remaining`, `length`, `peekRemaining()`, `toJson()`, `restore(json) -> SdkResult<void>`. Mỗi vòng phát đúng một lần mỗi phần tử (kể cả bản sao); vòng mới không bắt đầu bằng giá trị vừa kết thúc vòng trước khi có từ hai giá trị khác nhau, nếu tất cả bằng nhau thì bỏ qua ràng buộc, không ném lỗi (đúng "Đề xuất" của task).
- Lưu/khôi phục: lưu chỉ số các phần tử còn lại và phần tử vừa phát (không lưu trạng thái bộ ngẫu nhiên, nên không phụ thuộc loại `Random`); `restore` kiểm tra kiểu, chỉ số, và rằng phần còn lại là một tập con của một vòng đầy đủ; không ném lỗi.
- Test tìm ra một lỗi thật của tôi: `peekRemaining` trả theo thứ tự lưu (ngược) trong khi tài liệu nói là thứ tự sẽ phát; đã sửa mã, không sửa test.
- Test: 22 case. Mutation: 30 đột biến ban đầu, 3 sống sót: một guard "nhiều phần tử lưu hơn một vòng" thật sự thừa (kiểm tập con đã chặn) nên xoá; một điều kiện `_hasLast &&` chỉ lộ ra với phần tử `null`, nên thêm hai test với `ShuffleBag<int?>`; các đột biến đó sau đó đều bị bắt.
- Dartdoc có đoạn "khi nào dùng ShuffleBag, PityTable, SfxVariantPicker".

