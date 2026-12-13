# Thông Âm (`ThongAm` — `com.thongam.app`)

Ứng dụng Clean-Room đa nền tảng (**Điện thoại Android + Laptop Windows + Web Preview**) giúp bạn **nói Tiếng Việt → chọn phát ra 1 trong 24 ngôn ngữ tùy ý** và **nghe mọi cuộc gọi / livestream toàn cầu** (Zoom, Google Meet, Teams, Discord, WhatsApp, YouTube, X Spaces, TikTok…) kèm **phụ đề song ngữ, biên bản họp AI và tự xuất Markdown sang Obsidian**.

## Tính năng đã hoàn thiện ở V1 (Vertical Slice)

- **Cầu 24 ngôn ngữ ưu tiên Tiếng Việt:** Chọn nhanh 1 chạm (Anh, Trung, Nhật, Hàn, Pháp, Đức, Tây Ban Nha, Nga, Thái) hoặc tìm kiếm không dấu trong 24 ngôn ngữ.
- **Đa nhà cung cấp AI (5 Providers):** Google Gemini API, OpenRouter, OpenAI, Ling / Ming, và máy chủ cục bộ tương thích OpenAI (Ollama, Whisper, vLLM) có nút **Kiểm tra kết nối** đo độ trễ trực tiếp.
- **Cầu nối Native Audio & Bảo vệ chia sẻ màn hình:**
  - **Windows (`windows/runner/thongam_native_bridge.cpp`):** WASAPI System Loopback 16kHz + cắt câu theo khoảng lặng, `SetWindowDisplayAffinity(WDA_EXCLUDEFROMCAPTURE)` ẩn khỏi chia sẻ màn hình, `HWND_TOPMOST`, tự quét thiết bị micro ảo **VB-Cable**.
  - **Android (`android/app/src/main/kotlin/com/thongam/thongam_app/`):** `AudioCaptureService` hỗ trợ `AudioPlaybackCapture` (Android 10+ cho YouTube, X Spaces, Livestream), chế độ **Cuộc gọi Loa ngoài** cho WhatsApp/Zoom/Meet/Teams/Zalo, Android `TextToSpeech` 24 ngôn ngữ và `FLAG_SECURE`.
- **Biên bản AI & Xuất Obsidian / SRT:** Tự xuất file Markdown kèm YAML frontmatter `thongam: 1`, cắt tên file an toàn 120 byte UTF-8 đúng dấu tiếng Việt, ghi nguyên tử (`temp → rename`), và sao chép phụ đề song ngữ `.srt`.
- **Từ điển thuật ngữ riêng:** Lưu tên riêng/thuật ngữ Việt–Anh chuyên ngành nạp vào prompt dịch để giảm tối đa nghe nhầm.

## Cách chạy & biên dịch

### 1. Chạy thử ngay trên trình duyệt (Chrome / Edge — đã sẵn sàng trên máy hiện tại)
```powershell
cd thongam_app
flutter run -d chrome
```

### 2. Chạy kiểm thử tự động
```powershell
cd thongam_app
dart analyze
flutter test
```

### 3. Biên dịch file cài đặt Android (`.apk`) & Laptop Windows (`.exe`)
- **Cách nhanh nhất (không cần cài Visual Studio hay Android Studio nặng trên laptop):** Đẩy thư mục `thongam_app/` lên 1 kho GitHub bất kỳ → mở tab **Actions** → chạy workflow `Build Thông Âm (Android APK & Windows EXE)` (`.github/workflows/build-release.yml`) → tải về 2 gói **Artifacts**:
  - `ThongAm-Android-APK` (`app-release.apk` — chép sang điện thoại Android cài dùng ngay)
  - `ThongAm-Windows-x64` (`ThongAm-Windows-x64.zip` — giải nén trên Laptop chạy `thongam_app.exe`)
- **Hoặc biên dịch trực tiếp trên máy cá nhân:**
  - Để build Android `.apk`: cài JDK 17 + Android SDK → chạy `flutter build apk --release`
  - Để build Windows `.exe`: cài Visual Studio (workload *Desktop development with C++*) → chạy `flutter build windows --release`

> **Lưu ý khi build từ thư mục có đường dẫn tiếng Việt dài:** Nếu công cụ Windows/Gradle báo lỗi đường dẫn Unicode, chỉ cần sao chép `thongam_app` sang đường dẫn không dấu (ví dụ `C:\dev\thongam_app`) trước khi build.
