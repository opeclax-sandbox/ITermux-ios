# ITermux — Developer Setup

## 1. Yêu cầu
- Mac chạy macOS tương thích với Xcode.
- Xcode và iOS SDK.
- Git.
- iPhone hoặc iOS Simulator.
- Linux host thử nghiệm có SSH server.

Ứng dụng iOS native cần macOS/Xcode để build và ký; không thể hoàn tất quy trình build iOS chỉ bằng iPhone.

## 2. Trạng thái repository
Repository hiện có tài liệu sản phẩm/kỹ thuật. Xcode project và source code chưa được tạo. Không giả định đã có scheme hoặc target để build.

## 3. Bootstrap Xcode project
1. Xcode → Create a new project → iOS App.
2. Product Name: ITermux.
3. Interface: SwiftUI.
4. Language: Swift.
5. Bundle ID đề xuất: com.itermux.terminal (xác minh chưa bị chiếm).
6. Deployment target đề xuất iOS 17; xác nhận sau dependency spike.
7. Tạo app target và test targets.
8. Tổ chức source theo ARCHITECTURE.md.

## 4. Dependency evaluation
Ứng viên: SwiftTerm và SwiftNIO SSH.

Trước khi thêm:
- Kiểm tra repo chính thức, release/tag, license và maintenance.
- Kiểm tra minimum iOS deployment target và Swift toolchain.
- Build thử simulator và thiết bị.
- Chứng minh PTY, host-key validation, resize và cancellation.
- Pin version đã kiểm thử; không dùng branch không ổn định trong release.

## 5. Workflow
1. Tạo issue cho từng milestone.
2. Mỗi feature dùng branch ngắn và pull request.
3. Bắt buộc review thay đổi liên quan security.
4. Chạy unit/UI tests trước merge.
5. Không commit provisioning profiles, certificates, API keys, private keys hoặc secrets.
6. Ghi quyết định mới trong docs/ADR/.

## 6. Build/test mẫu (sau khi có project)
Thay scheme và simulator bằng giá trị thực tế:

    xcodebuild -list -project ITermux.xcodeproj

    xcodebuild test \
      -project ITermux.xcodeproj \
      -scheme ITermux \
      -destination 'platform=iOS Simulator,name=iPhone 16'

Không báo build/test thành công cho tới khi chạy lệnh trong môi trường Xcode thực.

## 7. Git hygiene
- .gitignore cho DerivedData, build artifacts, user-specific Xcode state và secrets.
- Commit Package.resolved khi phù hợp chính sách dependency.
- Không commit .xcuserstate, signing material hoặc private SSH keys.
- Cập nhật README và test instructions khi workflow thay đổi.
