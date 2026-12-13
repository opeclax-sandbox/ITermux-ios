# ITermux — Phạm vi và kế hoạch MVP

## 1. Mục tiêu
Bản thử nghiệm nội bộ có Local Terminal offline và Remote Terminal qua SSH/PTY. Không yêu cầu tài khoản, cloud backend hoặc máy chủ do dự án vận hành.

## 2. P0 — Bắt buộc
- SwiftUI app shell và navigation.
- Terminal emulator view.
- Local built-ins: help, pwd, ls, cd, mkdir, touch, cat, echo, cp, mv, rm, clear.
- Filesystem giới hạn trong app sandbox.
- SSH host profiles: hostname, port, username.
- Password hoặc public-key authentication sau khi transport spike xác nhận.
- Host-key fingerprint verification.
- Interactive shell qua PTY.
- Terminal resize và Ctrl+C.
- Accessory keyboard: ESC, TAB, CTRL, ALT, arrows.
- Host metadata và preferences lưu local; credentials trong Keychain.
- Disconnect state và reconnect thủ công.

## 3. P1 — Sau MVP
- SFTP upload/download.
- Nhiều session/tab.
- Command history và snippets.
- Import/export host config không chứa secrets.
- Python/JavaScript local runtime sau khi đánh giá kỹ thuật, sandbox và App Store policy.

## 4. Ngoài MVP
- Linux kernel/root trên iPhone.
- Kho package Termux/Android.
- Tải và thực thi binary tùy ý.
- Linux VM/container local.
- Cloud sync, accounts, marketplace hoặc backend.
- Port forwarding nâng cao.

## 5. Kế hoạch 21 ngày làm việc (ước lượng)
| Giai đoạn | Thời lượng | Kết quả |
|---|---:|---|
| Bootstrap + design system | 2 ngày | Xcode project, navigation, theme |
| Terminal view + engine contract | 3 ngày | Renderer và runtime protocol |
| Local runtime | 4 ngày | Parser, built-ins, sandbox FS |
| SSH spike + PTY | 4 ngày | Kết nối shell tương tác |
| Security + profiles | 3 ngày | Keychain, host-key store |
| Integration + QA | 5 ngày | Test suite, bug fixes, beta |
| **Tổng** | **21 ngày** | **MVP candidate** |

Ước lượng phụ thuộc vào macOS/Xcode, thư viện và kết quả SSH spike; không phải cam kết phát hành.

## 6. Milestones / Definition of Done

### M1 — App shell
- Build simulator thành công.
- Có Terminal, Files, Connections, Settings.
- Dark theme và monospace.

### M2 — Local terminal
- Bộ lệnh P0 hoạt động.
- File operations chỉ trong sandbox.
- Path traversal bị chặn.
- stdout/stderr và lỗi nhất quán.

### M3 — SSH
- Kết nối host thử nghiệm.
- Host-key verification.
- PTY shell tương tác.
- Resize và Ctrl+C hoạt động.
- Disconnect không crash.

### M4 — Beta
- Không có secrets trong log/database plaintext.
- Unit, integration và UI tests đạt.
- README/build instructions cập nhật.
- Archive/TestFlight chỉ khi signing hợp lệ.

## 7. Thứ tự triển khai
1. Tạo Xcode project và CI build.
2. Tích hợp SwiftTerm, kiểm tra license/iOS target/keyboard.
3. Định nghĩa Runtime protocol.
4. Hoàn thiện LocalRuntime.
5. Làm SSH transport spike, xác minh PTY và host key.
6. Tích hợp SSHRuntime.
7. Hoàn thiện Keychain và UX xác minh host.
8. Kiểm thử simulator và iPhone thật.
9. Đóng gói beta.

## 8. Chỉ số nghiệm thu
- 100% built-in P0 có unit tests.
- Không có đường dẫn local thoát sandbox.
- Không có credentials/private keys trong log hoặc SwiftData.
- Host key thay đổi không được âm thầm chấp nhận.
- Không crash trong connect/disconnect/reconnect.
