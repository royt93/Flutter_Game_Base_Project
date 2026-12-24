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

- [x] Chốt API/giới hạn và mọi lựa chọn còn mở qua AskUserQuestion.
- [x] Test đỏ trước mã, đối chiếu vét cạn trên 3x3 và 4x4, đề nhiều nghiệm/không nghiệm, seed tất định và đầu vào sai.
- [x] Đột biến có timeout, kill cả nhóm tiến trình; giải thích từng survivor.
- [x] Export, snapshot API, CHANGELOG và dartdoc tiếng Anh.
- [x] Analyze, test gốc và các cổng chất lượng; ghi kết quả thật khi đóng task.

## Kết quả thực hiện

- Hai lựa chọn thiết kế chốt qua AskUserQuestion: bộ giải viết riêng, KHÔNG đụng mã Sudoku đã phát hành; bốn phép tính, trong đó trừ và chia chỉ cho lồng đúng hai ô. Phạm vi sinh đề + kiểm tra + giải do bạn chọn từ trước.
- API: `KenKen.solve({size, cages, maxSolutions = 2, maxNodes = 200000})`, `KenKen.check({size, cages, board})`, `KenKenGenerator.generate({size, seed, maxAttempts = 100, maxNodesPerCheck = 200000})`; kiểu `KenKenCage`, `KenKenOperation`, `KenKenPuzzle` (`size`, `cages`, `solution`, `attempts`), `KenKenSolveResult` (`complete` là false khi hết ngân sách), `KenKenCheck`. Cỡ 3..6.
- Luật lồng (sai là validation): phủ mỗi ô đúng một lần, mỗi lồng liền thông qua cạnh chung, ô đơn có mục tiêu 1..n, cộng và nhân 2..8 ô mục tiêu 1..100000, trừ đúng hai ô mục tiêu 1..n-1 (hiệu tuyệt đối), chia đúng hai ô mục tiêu 2..n và phải chia hết.
- Sinh đề: Latin square ngẫu nhiên theo seed, chia lồng ngẫu nhiên 1 đến 3 ô, giữ bàn đầu tiên mà bộ giải chứng minh có đúng một nghiệm; kiểm tra hết ngân sách tính là không duy nhất nên không bao giờ ra đề nhiều nghiệm. Đo trước bằng Python: trung bình khoảng 1.6 lần thử ở mọi cỡ 3..6 (20 seed mỗi cỡ, tối đa 8 lần thử), nên mặc định 100 lần là dư. Hết lần thử là lỗi KHÔNG thuộc validation, `retryable: true`.
- Giá trị chuẩn: 9 đề (cỡ 3..6, seed âm và lớn, hai đề cần 3 và 8 lần thử) gồm đáp án, danh sách lồng, phép tính, mục tiêu và số lần thử, tính độc lập bằng Python cài lại thuật toán và `SeededRandom`; cùng số nút tối thiểu 21 cho đề 3x3 cơ sở. Bộ đếm vét cạn viết riêng trong test (mọi Latin square bậc 3 và 4) đối chiếu 220 đề lồng ngẫu nhiên: số nghiệm khớp tuyệt đối ở các ca 0, 1 và nhiều nghiệm.
- Test: 25 case. Mutant: 82 mutant (hai mutant do tôi viết sai, không đổi hành vi), lượt đầu 6 sống sót: bốn thiếu test (phép chia không chẵn, lồng chia 3 ô, ngân sách chính xác, ngân sách hết sau khi đã thấy một nghiệm), một mã dư (gán lại ô về 0 khi quay lui, xoá), một mutant tương đương do tôi dựng. Chạy lại mười mutant liên quan: 10/10 bị bắt.
- Giới hạn: không có gợi ý, không sinh đề lồng lớn hơn 3 ô, không xếp độ khó; độ khó phụ thuộc cỡ bảng.
- Cổng cuối: analyze sạch, 5749 test gốc, API check, dartdoc, 5 quality gate đạt. Chưa có màn demo.

