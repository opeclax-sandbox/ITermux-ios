![image](https://github.com/user-attachments/assets/5268d38a-7686-4e00-ac14-92ce0c8191ad)
# ITermux

ITermux is a native iOS terminal app with a hybrid architecture: a sandboxed offline local command runtime and, in a later milestone, SSH access to real Linux hosts.

> Current milestone: v0.1 Local Runtime scaffold. SSH is not implemented yet. This repository has not been built or signed in Xcode in the current environment.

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

The app uses a local Swift package at the repository root (`Package.swift`); no SSH server or backend is required for v0.1.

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

## Architecture
See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [docs/MVP_PLAN.md](docs/MVP_PLAN.md) and [docs/SECURITY.md](docs/SECURITY.md). The SSH runtime, PTY, host-key verification and SFTP remain future work.

## License
See [LICENSE](LICENSE). Third-party dependency licenses and attribution must be reviewed before adding dependencies.
