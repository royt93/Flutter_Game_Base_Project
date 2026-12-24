---
id: FEAT-276
title: "KenKen và Latin square: sinh đề duy nhất nghiệm, kiểm tra và giải"
type: feature
layer: lib/core/utils
priority: P4
effort: L
source: "Owner chọn ý tưởng và phạm vi có sinh đề 2026-12-23"
---

## Hiện trạng đã kiểm

`Sudoku` đã có bộ tìm kiếm riêng nhưng private; `Grid`, `SeededRandom` và `SdkResult` đã có. Chưa có KenKen hay Latin square.

## Phạm vi đề xuất

- Lưới `n x n`, `n` từ 3 đến 6; mỗi hàng và cột chứa mỗi số 1..n một lần.
- Lồng phép tính cộng, trừ, nhân, chia hoặc ô đơn do caller cung cấp; kiểm tra ô thuộc đúng một lồng, lồng liền kề, mục tiêu và phép tính hợp lệ.
- `solve` đếm tối đa N nghiệm với ngân sách nút, báo rõ khi ngân sách hết.
- `generate` tạo Latin square có seed, chia lồng, chọn phép tính, và chỉ giữ đề duy nhất nghiệm; hết ngân sách thì thử lại có giới hạn hoặc trả lỗi, không treo.
- `check` báo ô vi phạm hàng, cột và lồng; không bịa gợi ý ngoài các suy luận đã chứng minh.
- Chốt có tách bộ giải chung với Sudoku hay giữ tách biệt, độ lớn lồng và chính sách trừ/chia hai ô.

## Rủi ro

Task lớn; sinh duy nhất nghiệm có thể tốn nhiều lần thử và tùy cấu hình lồng. Không đổi hành vi `Sudoku` đã phát hành khi tách mã dùng chung; nếu tách, phải giữ nguyên test và giá trị chuẩn hiện có.

## Nghiệm thu

- [ ] Chốt API/giới hạn và mọi lựa chọn còn mở qua AskUserQuestion.
- [ ] Test đỏ trước mã, đối chiếu vét cạn trên 3x3 và 4x4, đề nhiều nghiệm/không nghiệm, seed tất định và đầu vào sai.
- [ ] Đột biến có timeout, kill cả nhóm tiến trình; giải thích từng survivor.
- [ ] Export, snapshot API, CHANGELOG và dartdoc tiếng Anh.
- [ ] Analyze, test gốc và các cổng chất lượng; ghi kết quả thật khi đóng task.
