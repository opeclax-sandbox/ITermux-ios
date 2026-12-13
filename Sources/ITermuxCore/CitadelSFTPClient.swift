@preconcurrency import Citadel
import Foundation
import NIO

public enum CitadelSFTPError: Error, LocalizedError, Sendable {
    case invalidRemotePath

    public var errorDescription: String? {
        switch self {
        case .invalidRemotePath: return "The remote path is empty or invalid."
        }
    }
}

private actor SFTPUploadSource {
    private let handle: FileHandle
    init(url: URL) throws { handle = try FileHandle(forReadingFrom: url) }
    func nextChunk(maximumSize: Int) throws -> Data {
        try handle.read(upToCount: maximumSize) ?? Data()
    }
    func close() { try? handle.close() }
}

private actor SFTPDownloadSink {
    private let destination: URL
    private let temporary: URL
    private let handle: FileHandle

    init(destination: URL) throws {
        self.destination = destination
        self.temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(".\(destination.lastPathComponent).itermux-download")
        FileManager.default.createFile(atPath: temporary.path, contents: nil)
        self.handle = try FileHandle(forWritingTo: temporary)
    }

    func append(_ data: Data) throws {
        try handle.write(contentsOf: data)
    }

    func finish() throws {
        try handle.close()
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.moveItem(at: temporary, to: destination)
    }

    func cancel() {
        try? handle.close()
        try? FileManager.default.removeItem(at: temporary)
    }
}

/// SFTP adapter backed by Citadel's SFTP v3 client. Operations stream file
/// transfers in bounded chunks and close each subsystem channel deterministically.
public actor CitadelSFTPClient: ITermuxCore.SFTPClient {
    private let sshClient: SSHClient
    private let chunkSize = 32 * 1024

    public init(sshClient: SSHClient) {
        self.sshClient = sshClient
    }

    public func listDirectory(at path: String) async throws -> [SFTPEntry] {
        try validate(path)
        let sftp = try await sshClient.openSFTP()
        do {
            let names = try await sftp.listDirectory(atPath: path)
            let entries = names.flatMap(\.components).compactMap { item -> SFTPEntry? in
                let name = item.filename
                guard name != ".", name != ".." else { return nil }
                let permissions = item.attributes.permissions
                let isDirectory = permissions.map { ($0 & 0o170000) == 0o040000 } ?? false
                let size = Int64(item.attributes.size ?? 0)
                let base = path == "/" ? "" : path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                let fullPath = path.hasPrefix("/")
                    ? "/" + [base, name].filter { !$0.isEmpty }.joined(separator: "/")
                    : [base, name].filter { !$0.isEmpty }.joined(separator: "/")
                return SFTPEntry(name: name, path: fullPath, isDirectory: isDirectory, size: size)
            }
            try await sftp.close()
            return entries
        } catch {
            try? await sftp.close()
            throw error
        }
    }

    public func upload(localFile: URL, to remotePath: String) async throws {
        try validate(remotePath)
        let source = try SFTPUploadSource(url: localFile)
        defer { Task { await source.close() } }

        let sftp = try await sshClient.openSFTP()
        do {
            try await sftp.withFile(filePath: remotePath, flags: [.write, .create, .truncate]) { remoteFile in
                var offset: UInt64 = 0
                while true {
                    let data = try await source.nextChunk(maximumSize: self.chunkSize)
                    if data.isEmpty { break }
                    try await remoteFile.write(ByteBuffer(data: data), at: offset)
                    offset += UInt64(data.count)
                }
            }
            try await sftp.close()
        } catch {
            try? await sftp.close()
            throw error
        }
    }

    public func download(remotePath: String, to localFile: URL) async throws {
        try validate(remotePath)
        let sink = try SFTPDownloadSink(destination: localFile)
        let sftp = try await sshClient.openSFTP()
        do {
            try await sftp.withFile(filePath: remotePath, flags: .read) { remoteFile in
                let attributes = try await remoteFile.readAttributes()
                var offset: UInt64 = 0
                while attributes.size.map({ offset < $0 }) ?? true {
                    let remaining = attributes.size.map {
                        UInt32(min(UInt64(self.chunkSize), $0 - offset))
                    } ?? UInt32(self.chunkSize)
                    let buffer = try await remoteFile.read(from: offset, length: remaining)
                    guard buffer.readableBytes > 0 else { break }
                    let data = Data(buffer.readableBytesView)
                    try await sink.append(data)
                    offset += UInt64(data.count)
                }
            }
            try await sftp.close()
            try await sink.finish()
        } catch {
            try? await sftp.close()
            await sink.cancel()
            throw error
        }
    }

    public func rename(remotePath: String, to newRemotePath: String) async throws {
        try validate(remotePath)
        try validate(newRemotePath)
        let sftp = try await sshClient.openSFTP()
        do {
            try await sftp.rename(at: remotePath, to: newRemotePath)
            try await sftp.close()
        } catch {
            try? await sftp.close()
            throw error
        }
    }

    public func remove(remotePath: String, isDirectory: Bool) async throws {
        try validate(remotePath)
        let sftp = try await sshClient.openSFTP()
        do {
            if isDirectory {
                try await sftp.rmdir(at: remotePath)
            } else {
                try await sftp.remove(at: remotePath)
            }
            try await sftp.close()
        } catch {
            try? await sftp.close()
            throw error
        }
    }

    private func validate(_ path: String) throws {
        guard !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !path.contains("\0") else {
            throw CitadelSFTPError.invalidRemotePath
        }
    }
}
