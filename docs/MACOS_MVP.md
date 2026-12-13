# ITermux for macOS — Hybrid MVP

## Architecture

- **Shared engine:** the existing `ITermuxCore` Swift package remains the source of truth for `TerminalEngine`, `LocalRuntime`, command parsing, command results and sandboxed filesystem behavior.
- **Platform UI:** `macOS/Sources/ITermuxMacOS` is a separate SwiftUI desktop executable. It does not duplicate terminal command execution logic.
- **Platform boundary:** iOS continues to use its existing app target and views. macOS gets a native `NavigationSplitView`, toolbar, keyboard commands, Settings scene and resizable desktop window.

## Current MVP slice

- Native macOS app entry point and foreground Dock activation.
- Sidebar navigation for Terminal, Files, Connections and Settings.
- Native macOS shell session through forkpty, keyboard forwarding, streamed PTY output, Ctrl+C and resize handling.
- Keyboard menu actions for command focus and help insertion.
- Shared runtime configuration surfaced in Settings.

## Explicit limitations

The iOS/shared `LocalRuntime` remains a built-in sandboxed command interpreter. The macOS app now has a separate native shell path using the host's /bin/zsh or /bin/bash through forkpty. The PTY streams the terminal's combined stdout/stderr byte stream, accepts keyboard input, supports ETX/Ctrl+C and window-size updates. This is a macOS host shell, not Linux userspace or Linux-kernel compatibility. Full VT emulation (ANSI/alternate screen, mouse reporting and advanced terminal modes), SSH transport, SFTP and host-key verification are not yet implemented. The Files and Connections screens remain foundations/placeholders.

## Build and run

On macOS 14+ with Xcode 16 / Swift 6:

```sh
swift test
swift build --package-path macOS --product ITermuxMacOS
./script/build_and_run.sh
./script/build_and_run.sh --verify
```

The run script stages a local `dist/ITermux.app` bundle around the SwiftPM executable. Signing, notarization and distribution packaging are separate release tasks.
