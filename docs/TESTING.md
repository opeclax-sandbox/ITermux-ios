# ITermux — Test Plan & Acceptance

## 1. Test layers
- Unit: parser, built-in commands, path resolver, session state.
- Integration: LocalRuntime + sandbox filesystem; SSH transport + Linux test host.
- UI: navigation, keyboard toolbar, connection form, host verification.
- Manual device: iPhone thật, Wi-Fi/cellular transitions, background/foreground.

## 2. Local runtime
| Area | Test |
|---|---|
| Parser | Empty input, quotes, whitespace, invalid args |
| pwd/cd | Current directory, relative path, invalid directory |
| ls/cat | Empty folder, Unicode filename, missing file |
| mkdir/touch | Existing path, nested path, permission error |
| cp/mv | Same source/destination, overwrite policy |
| rm | File, directory policy, confirmation |
| Security | ../, absolute path, symlink escape; symlinks hidden from Files listing |
| Files API | Create/read/write/rename/delete, invalid names, duplicate names |
| Files sync | Terminal touch/mkdir/mv/rm reflected in Files after command output |
| Directory state | Rename current/parent directory; delete current directory resets to root |
| Output | stdout, stderr, exit code, large output bounds |

Expected: không thao tác nào đọc/ghi ngoài local root.

## 3. SSH
- DNS failure, unreachable host, timeout.
- Authentication failure.
- Unknown, matching, changed host key.
- Password/public-key auth nếu được hỗ trợ.
- PTY open và interactive prompt.
- ANSI output và Unicode.
- Resize terminal.
- Ctrl+C, Tab, arrow keys.
- Large output.
- Network loss, server closes channel, reconnect.
- Background/foreground transition.

Expected: lỗi có hướng xử lý; host verification không bị tắt âm thầm.

## 4. UI
- First launch vào Local Terminal.
- Chuyển tab và quay lại session.
- Add/edit/delete SSH host.
- Secret không hiển thị sau khi lưu.
- Fingerprint confirmation rõ ràng.
- Keyboard toolbar gửi đúng control sequences.
- Font size và scrollback settings áp dụng.
- File browser refreshes after Terminal output while the Files tab remains mounted.
- Create, edit, rename, delete files/folders; verify confirmation and error states.
- Symlink entries are omitted from the browser; direct access outside sandbox is rejected.
- File import/export dùng document picker.

## 5. Performance/reliability
- Giới hạn scrollback để tránh tăng memory vô hạn.
- Test output dài và connect/disconnect lặp.
- Main thread không bị block bởi output parsing.
- Kiểm tra cancellation và task cleanup.
- Profile trên iPhone thật.

## 6. Release gates
- [ ] P0 unit tests pass.
- [ ] Local containment tests pass.
- [ ] SSH host-key tests pass.
- [ ] Không còn critical/high dependency issue chưa xử lý.
- [ ] UI smoke tests trên iOS hỗ trợ.
- [ ] Manual smoke test không crash.
- [ ] Archive thành công với signing hợp lệ.
