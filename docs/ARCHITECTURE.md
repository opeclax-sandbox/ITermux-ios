# ITermux — Kiến trúc kỹ thuật

## 1. Mục tiêu
ITermux có hai runtime riêng, dùng chung terminal UI:
1. LocalRuntime: built-in commands hoạt động offline trong app sandbox.
2. RemoteRuntime: SSH tới Linux host, mở interactive shell qua PTY.

Không yêu cầu backend. Host metadata lưu cục bộ; secrets lưu trong Keychain.

## 2. Sơ đồ thành phần

    ITermuxApp (SwiftUI)
      ├── Navigation / Tabs
      ├── TerminalView (SwiftTerm adapter)
      │     └── TerminalEngine
      │           ├── Runtime protocol
      │           │     ├── LocalRuntime
      │           │     │     ├── CommandParser
      │           │     │     ├── BuiltinCommandRegistry
      │           │     │     └── SandboxFileSystem
      │           │     └── SSHRuntime
      │           │           ├── SSHTransport
      │           │           ├── PTYChannel
      │           │           └── SFTPClient (post-MVP)
      │           └── SessionManager
      ├── ConnectionManager
      ├── FileBrowser
      ├── Persistence (SwiftData)
      └── Security (Keychain + HostKeyStore)

## 3. Module boundaries

### App / Presentation
SwiftUI navigation, terminal screen, file browser, connection list và settings. UI không tự chạy lệnh, không lưu secret. Dùng view model/state để trình bày session state.

### TerminalEngine
Định nghĩa runtime abstraction:
- start(configuration:)
- sendInput(_:)
- resize(columns:rows:)
- sendSignal(_:) hoặc interrupt tương đương
- output stream
- close()

Thiết kế bằng Swift concurrency (async/await, AsyncStream) với cancellation rõ ràng. UI không phụ thuộc trực tiếp LocalRuntime hay SSH implementation.

### LocalRuntime
- Chỉ chạy built-in commands đã đăng ký.
- Root directory nằm trong container của app.
- Chuẩn hóa path, ngăn path traversal và symlink escape.
- Không gọi Process, không giả lập root, không thực thi binary tùy ý.
- Parser MVP không tuyên bố tương thích POSIX/Bash.

Lệnh dự kiến: help, pwd, ls, cd, mkdir, touch, cat, echo, cp, mv, rm, clear. Mỗi handler cần validate arguments, stdout/stderr và exit status.

### RemoteRuntime
- SSH transport được bọc sau protocol nội bộ.
- Xác minh host key/fingerprint.
- Mở session channel và yêu cầu PTY.
- Chuyển byte stream hai chiều; xử lý resize, EOF, disconnect và cancellation.
- Không log password, private key hoặc output nhạy cảm.
- SFTP là phần mở rộng sau khi SSH shell ổn định.

### Persistence
SwiftData lưu metadata không nhạy cảm: tên host, hostname, port, username, terminal preferences và thời điểm kết nối. Secret chỉ tham chiếu bằng Keychain item identifier.

## 4. Terminal rendering
SwiftTerm là ứng viên terminal renderer/emulator. Trước khi tích hợp:
- Xác minh iOS deployment target và Swift toolchain.
- Rà soát license và attribution.
- Viết adapter giữa terminal delegate và Runtime protocol.
- Kiểm thử ANSI, cursor movement, Unicode, resize, alternate screen và input sequences.

## 5. SSH transport
SwiftNIO SSH là ứng viên cần technical spike. Xác minh iOS target, authentication, host-key verification, interactive shell + PTY, resize, channel close, cancellation, license và dependency tree. Không khóa API/version trước khi build/test thành công.

## 6. Luồng dữ liệu

### Local
Input → parser → command handler → sandbox filesystem → stdout/stderr/exit status → terminal view.

### SSH
Chọn host → lấy secret từ Keychain → connect → verify host key → mở PTY → truyền dữ liệu hai chiều. Khi disconnect, đóng channel và cập nhật session state.

## 7. Cấu trúc source đề xuất

    ITermux/
      App/
      Core/TerminalEngine/
      Core/Session/
      LocalRuntime/
      RemoteRuntime/
      TerminalUI/
      Connections/
      Files/
      Persistence/
      Security/
      Resources/
    ITermuxTests/
      Unit/
      Integration/
    ITermuxUITests/
    docs/

## 8. Nền tảng
- UI: SwiftUI; UIViewRepresentable nếu cần nhúng UIKit terminal view.
- Language: Swift 6.
- Persistence: SwiftData.
- Secrets: Keychain.
- Minimum iOS đề xuất: iOS 17+, xác nhận sau dependency spike.
- Backend: không cần cho MVP.
- CI: macOS runner + Xcode + XCTest.

## 9. Rủi ro
| Rủi ro | Giảm thiểu |
|---|---|
| SSH package thiếu PTY/iOS support | Spike sớm, giữ transport sau protocol |
| Không thể chạy Linux binaries local | Built-ins local; Linux qua SSH |
| Bàn phím iOS thiếu phím terminal | Accessory toolbar + UI tests |
| App suspend làm SSH disconnect | Lưu state, thông báo, reconnect |
| License/dependency không phù hợp | Audit trước khi merge |
