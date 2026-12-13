# ITermux iPhone device validation

A GitHub Actions Simulator build does not validate a physical iPhone. Complete this checklist on a signed device build before declaring the milestone device-tested.

## Terminal and keyboard
- [ ] Launch app and switch between Terminal, Files, Connections and Settings.
- [ ] Tap command field; confirm keyboard appears and input remains visible above it.
- [ ] Enter commands with spaces and quoted arguments; submit using keyboard Go and run button.
- [ ] Verify TAB, CANCEL, history up/down, and quick-command buttons.
- [ ] Confirm new output scrolls to bottom; manually scroll upward and inspect scrollback behavior.
- [ ] Rotate device and verify terminal layout and text selection.
- [ ] Test VoiceOver labels and Dynamic Type behavior.

## Terminal text selection and clipboard
- [ ] Long-press terminal output to enter native text selection; drag handles to select an exact range across lines.
- [ ] Confirm selected text is visibly highlighted and selection handles remain usable while scrolling.
- [ ] Confirm finishing a selection copies the selected text to the iOS system clipboard.
- [ ] Long-press and use Select All, Copy and Paste from the native context menu where applicable.
- [ ] Paste text into the terminal command field and confirm Unicode, spaces and newlines are handled safely.
- [ ] Verify copy/paste does not execute pasted commands automatically; user must explicitly submit a command.

## Local Files
- [ ] Create directory and file with `mkdir` and `touch`.
- [ ] Confirm Files tab refresh shows both entries.
- [ ] Verify long names, empty directory, nested directories and large directory listing.
- [ ] Confirm app restart preserves sandbox contents.
- [ ] Attempt traversal paths and confirm access remains inside ITermux sandbox.

## SwiftTerm
- [ ] Confirm terminal output renders Unicode, ANSI colors, cursor control and line wrapping.
- [ ] Confirm 600-line scrollback and clear/reset behavior.
- [ ] Verify SwiftUI command entry remains usable with the SwiftTerm renderer.

## SSH/SFTP release gate
- [ ] Connect the concrete SSH transport to `SSHHostKeyTrustStore`; show the SHA-256 fingerprint and require explicit user confirmation for first trust. A changed fingerprint must block the connection until the user explicitly reviews and replaces the pin.
- [ ] Verify the host-key trust store persists fingerprints in the dedicated device-only Keychain service and never silently accepts unknown or changed keys.
- [ ] Test password and public-key authentication.
- [ ] Verify private-key data is stored only in Keychain with device-only accessibility.
- [ ] Open PTY, resize it on rotation, stream output, send input, and close cleanly.
- [ ] Test SFTP list, upload, download, rename and delete, including permission errors and interrupted transfers.

Do not mark physical-device validation complete until the checklist is run on an actual iPhone. Do not enable remote connection UI until host-key verification and concrete SSH/SFTP implementations are present.
