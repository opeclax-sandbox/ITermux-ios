# ITermux macOS — PTY and Native Shell Runtime

## Implementation
- ITermuxPTY is a macOS-only C shim around forkpty(3).
- PTYSession owns the PTY master descriptor, shell PID, asynchronous output reader, input writes, terminal resize and interrupt handling.
- The default shell is /bin/zsh; /bin/bash can be selected by passing its absolute path.
- The shell inherits the app environment and starts as a login shell. The child sets TERM=xterm-256color and COLORTERM=truecolor.
- Ctrl+C is delivered as the terminal interrupt character (ETX), allowing the line discipline to signal the foreground process group.
- The PTY reader streams bytes to the SwiftUI view and bounds retained scrollback.

## Build
On macOS 14+ with Xcode 16 / Swift 6:
```sh
swift build --product ITermuxMacOS
swift test
```

## Current boundaries
This is the native macOS shell path; it is not Linux or an iOS runtime. It uses the host's installed /bin/zsh or /bin/bash and the user's macOS permissions. The initial UI provides line submission and an interrupt action; a full terminal emulator still needs VT parsing/rendering, raw key-event forwarding, alternate-screen support, mouse reporting, and comprehensive resize testing. Shell environment customization and a shell picker are follow-up tasks.

The C forkpty child path performs minimal setup before exec. Validate this behavior on supported macOS versions and under the app's actual launch environment before release.
