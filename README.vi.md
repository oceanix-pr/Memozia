<p align="center"><img src="docs/assets/logo.png" width="88" alt="Memozia"></p>

<h1 align="center">Memozia</h1>

<p align="center"><strong>Ghi lại cuộc họp. Giữ bản chép lời, tóm tắt và công việc tiếp theo ở cùng một nơi.</strong><br>Trợ lý họp thuần macOS, hỗ trợ xử lý trên thiết bị và tùy chọn kết nối dịch vụ cục bộ hoặc đám mây khác.</p>

<p align="center" dir="ltr"><a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a><br>
  <a href="README.ru.md">Русский</a> · <a href="README.ar.md">العربية</a> · <a href="README.th.md">ไทย</a> · <a href="README.ms.md">Bahasa Melayu</a> · Tiếng Việt · <a href="docs/PRODUCT_REFERENCE.md#繁體中文">繁體中文</a></p>

![Memozia ở chế độ thường hiển thị tóm tắt cuộc họp, các quyết định chính và công việc cần kiểm tra](docs/assets/screenshots/vi/03-summary.png)

## Bắt đầu sử dụng

1. **Cài bản xem trước** (chip Apple, macOS 15 trở lên). Tải tệp `-arm64.zip` từ [Releases](https://github.com/oceanix-pr/Memozia/releases), giải nén rồi chuyển `Memozia.app` vào thư mục Ứng dụng.
2. **Ghi âm hoặc nhập tệp.** Mở ứng dụng, đồng ý với chính sách quyền riêng tư, rồi bắt đầu ghi cuộc họp hoặc kéo tệp âm thanh hay video vào cửa sổ. Với bản ghi mới, chọn cuộc họp trực tuyến hoặc trực tiếp.
3. **Tạo bản chép lời.** Chọn bản ghi và nhấn **Chuyển ngữ**. Chế độ thường dùng nhận dạng giọng nói trên thiết bị của hệ thống từ macOS 26, và WhisperKit trên các phiên bản cũ hơn. Làm theo hướng dẫn để chuẩn bị thành phần hoặc mô hình ngôn ngữ cần thiết.
4. **Kiểm tra và theo dõi.** Dùng xử lý một chạm hoặc tạo tóm tắt riêng. Tải mô hình Qwen3.5-2B tích hợp khi được yêu cầu, kiểm tra tóm tắt và công việc, rồi xác nhận trước khi ghi vào Lời nhắc.

## Từ cuộc họp đến công việc tiếp theo

Đối chiếu bản chép lời có mốc thời gian và nhãn người nói với bản ghi gốc. Đọc tóm tắt, kiểm tra các công việc được đề xuất và chọn nội dung gửi đến Lời nhắc của macOS.

<table>
  <tr>
    <td width="50%"><a href="docs/assets/screenshots/vi/02-transcript.png"><img src="docs/assets/screenshots/vi/02-transcript.png" alt="Bản chép lời cuộc họp có mốc thời gian và nhãn người nói cho từng lượt phát biểu"></a></td>
    <td width="50%"><a href="docs/assets/screenshots/vi/04-action-items.png"><img src="docs/assets/screenshots/vi/04-action-items.png" alt="Ba công việc cần kiểm tra, người phụ trách từng việc và nút ghi vào Lời nhắc"></a></td>
  </tr>
  <tr><td align="center">Kiểm tra bản chép lời</td><td align="center">Kiểm tra công việc</td></tr>
</table>

## Bắt đầu đơn giản, mở rộng khi cần

- **Chế độ thường:** ghi âm, chép lời, tóm tắt, công việc, chụp màn hình và ghi chú trong giao diện gọn hơn. [Thư viện](docs/assets/screenshots/vi/01-workspace.png) tập hợp bản ghi và ghi chú trong một danh sách có tìm kiếm.
- **Chế độ chuyên nghiệp:** thêm mô hình tùy chỉnh, hồ sơ giọng nói, từ điển, phân tích video, quay màn hình, thao tác hàng loạt và chỉnh sửa chi tiết. Bật trong **Cài đặt → Giới thiệu**. Hai chế độ dùng chung bản ghi và ghi chú.
- **Chọn mô hình:** dùng Qwen3.5-2B cục bộ tích hợp, kết nối [Ollama hoặc LM Studio](docs/articles/local-meeting-notes.md), hoặc cấu hình nhà cung cấp đám mây. Chế độ chuyên nghiệp cũng hỗ trợ địa chỉ dịch vụ tùy chỉnh tương thích OpenAI.
- **Ngôn ngữ:** vào Cài đặt → Giới thiệu để chọn một trong [21 tùy chọn ngôn ngữ và biến thể khu vực cho giao diện](docs/PRODUCT_REFERENCE.md#multilingual-support-today). Chọn ngôn ngữ chép lời và tóm tắt trong cài đặt giọng nói.

<details>
<summary>Khám phá giao diện trong 24 giây</summary>

[![Video giới thiệu thư viện Memozia, bản chép lời có nhãn người nói, tóm tắt cuộc họp và bước kiểm tra công việc](docs/assets/demo/memozia-workflow.gif)](docs/assets/demo/memozia-workflow.mp4)

[Xem hoặc tải MP4](docs/assets/demo/memozia-workflow.mp4). Bản trình chiếu không có âm thanh này minh họa giao diện tiếng Anh. Tất cả ảnh chụp màn hình đều dùng một cuộc họp hư cấu để minh họa các bước thao tác. Thời lượng trình chiếu không phản ánh tốc độ xử lý của mô hình.

</details>

## Lời cảm ơn về thiết kế

Xin cảm ơn DickWu đã tạo ra [Apple Design Skill](https://github.com/dickwu/apple-design-skill), tài liệu tham khảo giúp chúng tôi rà soát giao diện Memozia trên macOS theo Human Interface Guidelines của Apple.

## Lần mở đầu tiên và thiết lập

Bản xem trước dùng chữ ký ad hoc và chưa qua quy trình xác thực (notarization) của Apple. Nếu macOS chặn ứng dụng, hãy làm theo [hướng dẫn của Apple](https://support.apple.com/vi-vn/102445). Không cần Xcode để sử dụng ứng dụng.

Quyền được yêu cầu khi dùng chức năng tương ứng: micrô hoặc âm thanh hệ thống để ghi âm, truy cập màn hình để chụp, và Lời nhắc để xuất công việc. Có thể cần tải mô hình trước khi xử lý cục bộ. Mô hình tích hợp chạy trong ứng dụng; Ollama và LM Studio cần được khởi động dưới dạng dịch vụ cục bộ riêng. Mở «Hướng dẫn bắt đầu» trong menu trợ giúp để xem cách dùng chế độ hiện tại.

## Xử lý dữ liệu

Bản ghi và ghi chú được lưu trên Mac theo mặc định. Chép lời trên đám mây sẽ tải âm thanh lên; mô hình ngôn ngữ hoặc thị giác từ xa nhận nội dung cần thiết cho yêu cầu. Việc che thông tin cá nhân trong văn bản cục bộ không áp dụng cho âm thanh, hình ảnh hoặc khung hình video. Khóa API và khóa mã hóa được lưu trong Chuỗi khóa macOS. Tải mô hình và kiểm tra cập nhật cũng sử dụng mạng.

## Tìm hiểu thêm và đóng góp

- [Ghi chú họp cục bộ](docs/articles/local-meeting-notes.md) · [Micrô và âm thanh hệ thống](docs/articles/macos-audio-capture.md) · [Bản ghi dài và khôi phục](docs/articles/long-recording-recovery.md) — bằng tiếng Anh.
- [Tham khảo sản phẩm](docs/PRODUCT_REFERENCE.md) · [Biên dịch từ mã nguồn](docs/BUILDING.md) · [Hướng dẫn đóng góp](CONTRIBUTING.md).
- Báo lỗi và đề xuất: [oceanix-pr@outlook.com](mailto:oceanix-pr@outlook.com).
- [Chính sách bảo mật](SECURITY.md) · [Thông báo bên thứ ba](THIRD_PARTY_NOTICES.md).

Mã nguồn được phát hành theo [giấy phép MIT](LICENSE). Thư viện, từ điển và mô hình được tải riêng giữ giấy phép tương ứng. Giấy phép mã nguồn không cấp quyền nhãn hiệu đối với tên hoặc biểu tượng Memozia.
