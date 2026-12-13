<p align="center">
  <img src="assets/branding/itermux-wordmark.svg" alt="ITermux — iOS Terminal, SSH and SFTP" width="560">
</p>

<p align="center">
  <img src="assets/branding/itermux-app-icon.svg" alt="ITermux app icon" width="160">
</p>

# ITermux

ITermux is a native iOS terminal app with a hybrid architecture: a sandboxed offline local command runtime, with secure remote SSH access under active development.

> Current milestone: v0.2 SSH runtime foundations. SwiftTerm rendering, Citadel transport scaffolding and host-key fingerprint pinning are in progress. Interactive iOS PTY, complete SFTP workflows and physical-device validation are not yet complete. Earlier GitHub Actions runs passed the simulator build and core tests; the latest changes still require CI verification.

## v0.1 features
- SwiftUI iOS app with Terminal, Files, Connections and Settings tabs.
- Local built-in command interpreter: help, pwd, ls, cd, mkdir, touch, cat, echo, cp, mv, rm, clear.
- Local file operations confined to the app's ITermux documents directory.
- Command history navigation, bounded terminal scrollback and error output.
- Swift Package core with XCTest source.

## Open the app
1. Open `ITermux.xcodeproj` in Xcode 16 or later.
2. Select the `ITermux` scheme and an iOS 17+ simulator or connected iPhone.
3. Choose a valid signing team for a physical device.
4. Build and run.

The app uses a local Swift package at the repository root (`Package.swift`). The local runtime works without an SSH server or backend.

## Run core tests
From a Mac with Swift 6 toolchain:

```bash
swift test
```

## Local command examples
```sh
help
pwd
mkdir notes
touch notes/todo.txt
ls notes
cat notes/todo.txt
echo hello ITermux
```

Absolute-looking paths are interpreted relative to the ITermux sandbox root. Path traversal outside that root is rejected. The local interpreter is intentionally not a POSIX shell: no pipes, redirection, shell expansion, package manager, Linux kernel, root access or arbitrary executable launching.

## Branding assets
- [App icon (SVG)](assets/branding/itermux-app-icon.svg)
- [Wordmark (SVG)](assets/branding/itermux-wordmark.svg)

## Architecture
See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [docs/MVP_PLAN.md](docs/MVP_PLAN.md) and [docs/SECURITY.md](docs/SECURITY.md). SSH authentication and host-key verification foundations are present; interactive PTY, SFTP operations, explicit host-key confirmation UI and end-to-end device testing remain in progress.

## License
See [LICENSE](LICENSE). Third-party dependency licenses and attribution must be reviewed before adding dependencies.
