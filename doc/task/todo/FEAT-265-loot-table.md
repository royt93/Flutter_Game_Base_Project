---
id: FEAT-265
title: "LootTable nhiều slot theo trọng số, rarity minima và unique cho một lần roll"
type: feature
layer: lib/core/utils
priority: P4
effort: M
source: "Đề xuất 2026-12-14; owner chọn đưa vào backlog"
---

## Hiện trạng đã kiểm

Đã có `weightedRandomPick`, `CompiledWeightedTable<T>` và `PityTable`. Chưa có một lần roll sinh nhiều slot với minima/unique phối hợp.

## Rủi ro đã nêu

Dễ trùng ba API sẵn có. Chỉ làm nhiều slot của MỘT lượt roll, re-use weighted primitives; không cài pity lịch sử qua nhiều lượt.

## Phạm vi đề xuất

- API ứng viên `LootTable<T>` gồm entries (item, weight, tags/rarity), sinh `LootResult<T>` bằng `Random`/`SeededRandom` với số slot, unique tuỳ chọn, và minima theo tag.
- Nếu constraints bất khả thi (không đủ entries/weight), trả validation failure; tuyệt đối không retry vô hạn. Runtime input sai phải `SdkFailure.validation`.
- Không thay `PityTable`: pity theo lịch sử nhiều lần vẫn thuộc API hiện tại.
- Test: constraints, unique, minima, table rỗng, impossible configuration, weight sai, seed determinism, reference check.

## Câu hỏi mở

Rarity theo thứ tự hay tag? Đề xuất: tag tuỳ ý và minima theo tag, không giả định mọi game có cùng tier order.

## Các bước

- [ ] Chốt API, biên và câu hỏi mở; nếu còn nhiều hướng đáng kể, hỏi owner trước khi code.
- [ ] Viết test trước; tính expected values độc lập; triển khai tối thiểu.
- [ ] `ArgumentError` cho cấu hình sai từ caller; `SdkFailure.validation` cho dữ liệu runtime không tin cậy.
- [ ] Mutation check: baseline xanh; timeout từng mutant và kill process group; không chạy mutant gây loop/OOM; stage source trước; giải thích survivor.
- [ ] Export/API snapshot/check, CHANGELOG `## Unreleased`, dartdoc.
- [ ] Analyze, root tests, 5 quality gates; ghi kết quả rồi move sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [ ] Scope, biên và failure contract được test.
- [ ] Kết quả được đối chiếu độc lập, survivor được giải thích.
- [ ] Public API có dartdoc về giới hạn và điều không hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/loot_table_test.dart`
