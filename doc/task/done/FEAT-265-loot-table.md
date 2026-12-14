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

- [x] Chốt API, biên và câu hỏi mở; nếu còn nhiều hướng đáng kể, hỏi owner trước khi code.
- [x] Viết test trước; tính expected values độc lập; triển khai tối thiểu.
- [x] `ArgumentError` cho cấu hình sai từ caller; `SdkFailure.validation` cho dữ liệu runtime không tin cậy.
- [x] Mutation check: baseline xanh; timeout từng mutant và kill process group; không chạy mutant gây loop/OOM; stage source trước; giải thích survivor.
- [x] Export/API snapshot/check, CHANGELOG `## Unreleased`, dartdoc.
- [x] Analyze, root tests, 5 quality gates; ghi kết quả rồi move sang `doc/task/done/`.

## Tiêu chí nghiệm thu

- [x] Scope, biên và failure contract được test.
- [x] Kết quả được đối chiếu độc lập, survivor được giải thích.
- [x] Public API có dartdoc về giới hạn và điều không hỗ trợ.

## Lệnh kiểm chứng nhanh

- `flutter test test/core/utils/loot_table_test.dart`

## Kết quả thực hiện

- Owner chốt qua AskUserQuestion: mỗi mục thuộc đúng một nhóm, không nhiều nhãn chồng lấn. Cách này cho phép xác minh điều kiện trước khi bốc mà không tìm tổ hợp hoặc thử lại vô hạn.
- API: `LootTable.create<T>(entries)` trả `SdkResult<LootTable<T>>`; `roll({slots, random, unique = false, minimumByGroup = const {}})` trả `SdkResult<LootResult<T>>`. `LootEntry` là dữ liệu bất biến gồm ID, item, group, weight; được kiểm trong `create`, không ném từ cấu hình runtime. `unique` theo ID, không theo equality của item.
- Phân bố được mô tả rõ: bốc đủ bảo đảm theo nhóm (tên nhóm sắp tăng), rồi bốc phần còn lại từ bảng chung, cuối cùng xáo kết quả. Không hứa cùng phân bố với bốc toàn cục rồi loại kết quả sai. Dùng lại `weightedRandomPick`; không thêm cơ chế pity lịch sử.
- Biên: 1..1000 mục, 0..100 ô; trọng số không âm hữu hạn với tổng dương hữu hạn. ID trùng/trống, nhóm trống, bảo đảm âm/bất khả thi/quá số ô, thiếu mục dương khi unique đều trả validation trước khi dùng random. Mục weight 0 không bao giờ rơi. Mỗi quota được chặn riêng trước cộng tổng để tránh tràn số nguyên.
- Test: 17 case, baseline đỏ trước khi có API; so một ô trực tiếp với weightedRandomPick; cách tham chiếu riêng dùng trừ trọng số trên 400 cấu hình nhiều nhóm; không lặp, nhóm bảo đảm, random xác định, sao chép input và kết quả bất biến, không pin bảo đảm ở đầu, các biên 100/1000 và cấu hình sai không tiêu thụ random.
- Kiểm tra mutant: 28 lượt đầu, 2 sống sót là thiếu test (nhãn chỉ khoảng trắng với quota 0; quota cực lớn bị kiểm tổng che). Thêm test dùng Random báo lỗi ngay nếu bị gọi để không chạy vòng lớn; chạy lại cả hai đều bị bắt. Tổng 30 lượt, không có survivor cuối; mã nguồn được khôi phục và kiểm bằng git diff.
- Cổng cuối: analyze sạch; 5498 test gốc đạt, API check, dartdoc và năm quality gate đạt. Không đổi giao diện/example nên không chạy thiết bị hay suite example cho mục này.
