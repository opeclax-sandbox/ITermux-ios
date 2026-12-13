import Combine
import Darwin
import Foundation
import ITermuxPTY

@MainActor
final class PTYSession: ObservableObject {
    @Published private(set) var output = ""
    @Published private(set) var isRunning = false
    @Published private(set) var shellName = "zsh"
    @Published private(set) var workingDirectory = FileManager.default.homeDirectoryForCurrentUser.path
    private var masterFD: Int32 = -1
    private var childPID: pid_t = 0
    private let readerQueue = DispatchQueue(label: "com.itermux.pty.reader", qos: .userInitiated)

    func start(shell: String = "/bin/zsh") {
        guard !isRunning else { return }
        var fd: Int32 = -1
        var pid: pid_t = 0
        let cwd = workingDirectory
        let result = shell.withCString { shellPath in
            cwd.withCString { directory in itermux_pty_spawn(shellPath, directory, &fd, &pid) }
        }
        guard result == 0 else {
            append("ITermux: unable to start PTY (errno \(errno)).\r\n")
            return
        }
        masterFD = fd
        childPID = pid
        _ = itermux_pty_resize(fd, 80, 24)
        shellName = URL(fileURLWithPath: shell).lastPathComponent
        isRunning = true
        append("ITermux macOS · \(shellName) · \(workingDirectory)\r\n")
        beginReading(fd: fd, pid: pid)
    }

    func send(_ text: String) {
        guard isRunning, masterFD >= 0 else { return }
        let bytes = Array(text.utf8)
        bytes.withUnsafeBytes { buffer in
            guard let base = buffer.baseAddress else { return }
            _ = itermux_pty_write(masterFD, base, buffer.count)
        }
    }
    func sendLine(_ line: String) { send(line + "\n") }
    func interrupt() { if isRunning && masterFD >= 0 { itermux_pty_interrupt(masterFD) } }
    func resize(columns: Int, rows: Int) {
        guard masterFD >= 0 else { return }
        _ = itermux_pty_resize(masterFD, UInt16(clamping: columns), UInt16(clamping: rows))
    }
    func stop() {
        guard masterFD >= 0 else { return }
        itermux_pty_close(masterFD, childPID)
        masterFD = -1; childPID = 0; isRunning = false
    }

    private func beginReading(fd: Int32, pid: pid_t) {
        readerQueue.async { [weak self] in
            var buffer = [UInt8](repeating: 0, count: 4096)
            while true {
                let count = buffer.withUnsafeMutableBytes { bytes -> Int in
                    guard let base = bytes.baseAddress else { return -1 }
                    return Int(itermux_pty_read(fd, base, bytes.count))
                }
                if count > 0 {
                    let chunk = String(decoding: buffer.prefix(count), as: UTF8.self)
                    Task { @MainActor [weak self] in
                        guard let self, self.childPID == pid else { return }
                        self.append(chunk)
                    }
                } else { break }
            }
            Task { @MainActor [weak self] in
                guard let self, self.childPID == pid else { return }
                Darwin.close(fd)
                var status: Int32 = 0
                _ = waitpid(pid, &status, WNOHANG)
                self.masterFD = -1; self.childPID = 0; self.isRunning = false
                self.append("\r\n[Shell process exited]\r\n")
            }
        }
    }
    private func append(_ text: String) {
        output.append(text)
        if output.count > 200_000 { output = String(output.suffix(160_000)) }
    }
}
