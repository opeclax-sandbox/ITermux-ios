# ITermux macOS — PTY and Native Shell Runtime

## Implementation
- ITermuxPTY is a macOS-only C shim around forkpty(3).
- PTYSession owns the PTY master descriptor, shell PID, asynchronous output reader, input writes, terminal resize and interrupt handling.
- The default shell is /bin/zsh; /bin/bash can be selected by passing its absolute path.
- The shell inherits the app environment and starts as a login shell. The child sets TERM=xterm-256color and COLORTERM=truecolor.
- The terminal forwards basic keyboard input and common control characters. Ctrl+C is delivered as ETX so the terminal line discipline can signal the foreground process group.
- PTY output is one combined byte stream for stdout and stderr, as expected for a terminal.
- The PTY reader streams bytes to the SwiftUI view and bounds retained scrollback.

## Build
On macOS 14+ with Xcode 16 / Swift 6:
```sh
swift build --product ITermuxMacOS
swift test
```

## Current boundaries
This is the native macOS shell path; it is not Linux or an iOS runtime. It uses the host's installed /bin/zsh or /bin/bash and the user's macOS permissions. The current view is a basic text surface with raw keyboard forwarding, not a complete VT emulator. ANSI escape-sequence interpretation, terminal colors, cursor positioning, alternate screen, mouse reporting, robust Unicode streaming and applications such as vim/top still require a terminal-emulation layer. SSH transport, SFTP, host-key verification, shell selection UI and environment customization remain follow-up work.

The C forkpty child path performs minimal setup before exec. Validate this behavior on supported macOS versions and under the app's actual launch environment before release.
