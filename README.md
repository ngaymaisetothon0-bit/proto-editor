# Proto Editor

> Proto Editor is a free, open-source video editor for Windows and Android, built for Vietnamese creators.
> Fork of [jub0t/Concat](https://github.com/jub0t/Concat) (AGPL-3.0).

Proto Editor là trình biên tập video mã nguồn mở, fork từ [Concat](https://github.com/jub0t/Concat) của jub0t (giấy phép AGPL-3.0).

## Tính năng

- **AutoSub** — tự động tạo phụ đề từ giọng nói (Whisper, chạy local), chia cue theo từ, highlight karaoke từng từ, font tiếng Việt đầy đủ dấu.
- **Giọng đọc tiếng Việt** — TTS tiếng Việt chạy local.
- **12.524 gói hiệu ứng** — filter, transition, effect và audio, gồm cả sticker tĩnh, sticker GIF động và nhập GIF làm sticker ("Sticker của tôi").
- **Tách nền** — AI Cutout, Chroma Key, Luma Key.
- **Timeline đa track** — kéo thả clip, keyframe, chạm vào điểm cắt để thêm transition.
- **Tự chỉnh màu** — phân tích clip và gợi ý thông số màu, chỉnh lại được, hoàn tác được.
- **Xuất video** — H.264/H.265 qua FFmpeg, xuất 9:16 cho TikTok/Reels/Shorts. Bản Android đã sửa lỗi xuất video đen và tối ưu tốc độ xuất.

## Tải bản dựng sẵn

- **Windows:** [Proto Editor trên Google Drive](https://drive.google.com/file/d/19gE9Pjha3wOiA7GQeZUUTnkNa9MdY6Gp/view?usp=drivesdk) — tải về, giải nén, chạy `Proto Editor.exe`. Không cần cài đặt.
- **Android (ARM64, điện thoại thật):** [APK trên Google Drive](https://drive.google.com/file/d/1ACxvxkoDz-sTh1bZKuvhbbszhv3c_HCV/view?usp=drivesdk)
- **Android (x86_64, giả lập):** [APK trên Google Drive](https://drive.google.com/file/d/1TVYtIxWhHI4sk4B3Y-uPddpOdeGzo5_C/view?usp=drivesdk)

Lưu ý: Windows SmartScreen có thể cảnh báo vì app chưa được ký số — chọn "More info" → "Run anyway". Bản Android hiện ký bằng debug keystore để test/sideload, chưa phải bản phát hành Play Store.

## Build từ source

Yêu cầu: Rust toolchain (stable), FFmpeg 7+ development libraries, cmake và C++ toolchain (cho whisper.cpp). Mã nguồn Rust nằm trong thư mục `src/`.

```powershell
git clone https://github.com/ngaymaisetothon0-bit/proto-editor.git
cd proto-editor\src
cargo build --profile quick -p concat --target x86_64-pc-windows-msvc
```

### File assets nhị phân

Repo này chủ yếu chứa file text. Một số file nhị phân (font, icon, model, sticker PNG/GIF) có thể không nằm trong repo do giới hạn của công cụ đẩy code; bản dựng sẵn ở link Drive phía trên đã gồm đủ các file cần để chạy.

## Giấy phép

Proto Editor được phát hành theo **GNU Affero General Public License v3.0 (AGPL-3.0)** — xem file [LICENSE](LICENSE). Bạn được tự do dùng, sửa, chia sẻ, nhưng mọi bản sửa đổi công khai đều phải giữ giấy phép AGPL-3.0 và công bố source tương ứng.

Mã nguồn của bản này: https://github.com/ngaymaisetothon0-bit/proto-editor

## Ghi công

Dựa trên [Concat](https://github.com/jub0t/Concat) của jub0t — cảm ơn tác giả gốc và cộng đồng mã nguồn mở.
