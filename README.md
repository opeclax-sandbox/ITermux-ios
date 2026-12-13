# ITermux

ITermux là ứng dụng terminal độc lập cho iPhone/iOS, lấy cảm hứng từ Termux nhưng tuân thủ sandbox và mô hình bảo mật của Apple.

> Trạng thái: tài liệu kiến trúc và kế hoạch MVP. Chưa có Xcode project, source code hoặc bản build.

## Mục tiêu
- Local mode: chạy bộ lệnh tích hợp trong app sandbox, không cần Internet.
- SSH mode: kết nối Linux host và chạy shell tương tác qua PTY.
- Một giao diện terminal thống nhất, phân biệt rõ LOCAL và REMOTE.
- Không cần backend do dự án vận hành.

## Tài liệu
- [Kiến trúc](docs/ARCHITECTURE.md)
- [Kế hoạch MVP](docs/MVP_PLAN.md)
- [Đặc tả sản phẩm/UI](docs/PRODUCT_SPEC.md)
- [Bảo mật](docs/SECURITY.md)
- [Kiểm thử/nghiệm thu](docs/TESTING.md)
- [Hướng dẫn phát triển](docs/DEVELOPMENT.md)
- [ADR 0001 — Hybrid Runtime](docs/ADR/0001-hybrid-runtime.md)

## Công nghệ định hướng
Swift 6, SwiftUI, SwiftTerm, SwiftData, iOS Keychain và SSH transport tương thích iOS. Phiên bản dependency phải được kiểm chứng trong Xcode trước khi khóa.

## Giới hạn nền tảng
iOS không cung cấp Linux kernel hoặc môi trường Android/Termux. Local mode là shell/runtime giới hạn do ITermux cung cấp trong sandbox; chương trình và lệnh Linux tổng quát chạy trên máy chủ từ xa qua SSH.

## Trạng thái
| Hạng mục | Trạng thái |
|---|---|
| Kiến trúc, MVP, UI, security, test docs | Đã tài liệu hóa |
| Xcode project / source code | Chưa triển khai |
| CI / build / TestFlight | Chưa thiết lập |

Xem [LICENSE](LICENSE). Dependency bên thứ ba phải được rà soát license và attribution trước khi phân phối.
