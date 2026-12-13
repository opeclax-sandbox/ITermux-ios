# ITermux for macOS — Hybrid MVP

## Architecture

- **Shared engine:** the existing `ITermuxCore` Swift package remains the source of truth for `TerminalEngine`, `LocalRuntime`, command parsing, command results and sandboxed filesystem behavior.
- **Platform UI:** `Sources/ITermuxMacOS` is a separate SwiftUI desktop executable. It does not duplicate terminal command execution logic.
- **Platform boundary:** iOS continues to use its existing app target and views. macOS gets a native `NavigationSplitView`, toolbar, keyboard commands, Settings scene and resizable desktop window.

## Current MVP slice

- Native macOS app entry point and foreground Dock activation.
- Sidebar navigation for Terminal, Files, Connections and Settings.
- Terminal output, command entry, shared command history and local sandbox commands.
- Keyboard menu actions for command focus and help insertion.
- Shared runtime configuration surfaced in Settings.

## Explicit limitations

The current shared `LocalRuntime` is a built-in command interpreter, not a POSIX shell or Linux userspace. This milestone does not claim Linux-kernel compatibility, arbitrary process execution, interactive PTY, SSH transport, SFTP or host-key verification. The Files and Connections screens are foundations/placeholders until those capabilities are implemented and tested.

## Build and run

On macOS 14+ with Xcode 16 / Swift 6:

```sh
swift test
./script/build_and_run.sh
./script/build_and_run.sh --verify
```

The run script stages a local `dist/ITermux.app` bundle around the SwiftPM executable. Signing, notarization and distribution packaging are separate release tasks.
