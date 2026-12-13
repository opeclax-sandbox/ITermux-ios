# ADR 0001: Hybrid Local + SSH Runtime

- Status: Accepted for MVP planning
- Date: 2026-12-13

## Context
ITermux cần chạy hữu ích offline trên iPhone và đồng thời cung cấp khả năng chạy lệnh Linux thực sự. iOS app sandbox không phải Linux environment; Android Termux packages không chạy trực tiếp trên iOS.

## Decision
Xây dựng hai runtime riêng dưới một terminal engine:
1. LocalRuntime: built-in commands và filesystem trong app sandbox.
2. SSHRuntime: shell tương tác trên Linux host qua SSH + PTY.

UI dùng chung terminal renderer và session abstraction. Không bắt buộc backend do dự án vận hành.

## Consequences
Positive:
- Local mode hoạt động offline.
- Remote mode sử dụng Linux host thực sự.
- Có thể thay SSH transport mà không viết lại UI.
- Ranh giới bảo mật local/remote rõ ràng.

Trade-offs:
- Local mode không phải Linux shell đầy đủ.
- Cần xử lý keyboard mapping và PTY.
- SSH sessions có thể bị ngắt khi iOS suspend app.
- Phải kiểm chứng thư viện SSH và terminal renderer trên iOS.

## Rejected alternatives

### Full Linux environment local
Không chọn cho MVP vì iOS không cung cấp Linux kernel/container thông thường và không thể hứa tương thích package Termux Android.

### SSH-only
Không chọn vì hybrid cần local commands hoạt động offline.

### Cloud shell backend
Không chọn vì tăng chi phí, vận hành và yêu cầu bảo mật; không cần thiết cho MVP.
