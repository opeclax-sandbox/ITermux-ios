# ITermux — Product & UI Specification

## 1. Sản phẩm
ITermux là terminal client native trên iPhone, kết hợp local command environment giới hạn với SSH client đến Linux host.

Đối tượng: developer, system administrator và người học command line cần terminal di động.

Nguyên tắc:
- Mở app là dùng được Local Terminal, không cần đăng nhập.
- Phân biệt LOCAL và SSH trong mọi session.
- Không quảng bá local mode là Linux đầy đủ.
- Hành động nguy hiểm có phản hồi/xác nhận.
- Bàn phím iOS có accessory keys.

## 2. Navigation
Tab bar: Terminal, Files, Connections, Settings. Terminal mở local session mặc định hoặc session gần nhất. Tạo remote session từ Connections.

## 3. Terminal screen
Thành phần:
- Header: session title và badge LOCAL hoặc remote host.
- Output viewport: terminal emulator.
- Input: iOS keyboard.
- Accessory row: ESC, TAB, CTRL, ALT, arrows, HOME, END.
- Actions: new session, close, reconnect.

States: Ready, Connecting, Host verification required, Connected, Disconnected, Error.

Input:
- Ctrl modifier có chỉ báo trạng thái.
- Tab gửi TAB tới remote PTY; local có thể hỗ trợ completion sau.
- Arrow keys gửi terminal escape sequences trong SSH.
- Ctrl+C gửi interrupt phù hợp runtime.

## 4. Files screen
- Hiển thị app documents và local working directory.
- Tạo folder/file, rename, move, copy, delete.
- Preview text.
- Import/export qua iOS document picker.
- Không truy cập toàn bộ filesystem iPhone.
- Remote SFTP browser là P1.

## 5. Connections screen
Host list: display name, hostname, port, username, auth type, last connected, host-key trust state.

Form: display name, host, port (mặc định 22), username, authentication method, password hoặc chọn/import key qua document picker.

Secrets phải lưu Keychain, không lưu trong persistence model và không xuất trong backup cấu hình.

## 6. Settings
- Theme: Dark (MVP), System (nếu triển khai).
- Font size.
- Scrollback limit.
- Haptic feedback.
- Confirm before delete.
- Command history on/off.
- Clear local history.

## 7. Visual direction
Dark-first, nền charcoal/near-black, monospace, accent xanh lá cho prompt/thành công. Màu cảnh báo có ý nghĩa; không dùng màu làm dấu hiệu duy nhất. Touch targets phù hợp iPhone.

## 8. Accessibility
- VoiceOver labels cho toolbar.
- Contrast cao.
- Không phụ thuộc gesture duy nhất.
- Có text state cho kết nối và lỗi.

## 9. Acceptance criteria
- Phân biệt local/remote ngay trên header.
- Local terminal hoạt động offline.
- Thêm/sửa/xóa host.
- Fingerprint hiển thị rõ trước khi trust host mới.
- Disconnect có thông báo và reconnect action.
- Files chỉ hiển thị vùng app được phép truy cập.
