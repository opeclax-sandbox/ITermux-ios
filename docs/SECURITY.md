# ITermux — Security Design

## 1. Mục tiêu
Bảo vệ SSH credentials/private keys, ngăn file access vượt sandbox, chống MITM, và tránh terminal data rò rỉ qua logs/analytics.

## 2. Secrets storage
- Dùng iOS Keychain cho password/private key hoặc secret references.
- SwiftData chỉ lưu metadata và Keychain item identifier.
- Không hardcode hoặc commit secrets.
- Không log credential, private key, auth payload hoặc command line chứa token.
- Xóa credential khi xóa host profile.
- Áp dụng Data Protection phù hợp cho file local.

## 3. SSH host verification
- Không tắt host-key verification.
- Lần đầu: hiển thị host, port, algorithm và fingerprint; yêu cầu xác nhận rõ.
- Lưu known host key/fingerprint an toàn.
- Fingerprint thay đổi: chặn mặc định, cảnh báo và yêu cầu xử lý out-of-band.
- Không tự động trust host mới khi reconnect.
- Test unknown, matching, changed và malformed host key.

## 4. Local filesystem containment
- Root directory nằm trong app container.
- Chuẩn hóa path và resolve symlink trước thao tác.
- Từ chối path traversal thoát root.
- Kiểm tra quyền ở từng file operation.
- Không expose absolute path ngoài container nếu không cần.
- Xác nhận thao tác xóa và hiển thị lỗi rõ.

## 5. Command execution
- MVP local dùng built-in command registry.
- Không dùng Process, shell system, JIT hoặc tải executable tùy ý.
- Không gửi lệnh local lên mạng ngoài ý muốn.
- Phân biệt local errors với remote exit status.
- Remote shell cần thể hiện rõ host đích.

## 6. Network
- SSH protocol hiện đại qua thư viện được duy trì.
- Không fallback plaintext.
- Timeout/cancellation cho connect, auth và channel.
- Không bỏ qua validation để khắc phục lỗi tiện dụng.
- Port forwarding tương lai cần cảnh báo và giới hạn.

## 7. Privacy and logs
- Không thu thập telemetry chứa terminal contents.
- Debug logs mặc định không chứa command/output.
- Diagnostic export phải opt-in, preview và redact secrets.
- Command history có tùy chọn tắt/xóa.

## 8. Threat model
| Threat | Control |
|---|---|
| MITM / host impersonation | Strict host-key verification |
| Credential leakage | Keychain, redacted logs |
| Path traversal | Root containment + symlink checks |
| Malicious remote output | Terminal emulator updates, bounded buffers |
| App suspension | Safe session lifecycle; không hứa SSH luôn sống |
| Dependency supply chain | Pin versions, audit license/advisories |
| Destructive local operation | Confirmation cho thao tác xóa |

## 9. Release checklist
- [ ] Không có secrets trong source, assets, logs hoặc database plaintext.
- [ ] Host key verification và tests.
- [ ] Path traversal/symlink escape tests.
- [ ] File protection phù hợp.
- [ ] Dependency/license audit.
- [ ] Privacy manifest và App Store privacy disclosures rà soát theo hành vi thực tế.
- [ ] Không thu terminal data ngoài ý muốn.
