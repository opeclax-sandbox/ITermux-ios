@preconcurrency import Citadel
import Foundation
import NIO

public enum CitadelSFTPError: Error, LocalizedError, Sendable {
    case notConnected
    case unsupportedFileType
    case invalidRemotePath

    public var errorDescription: String? {
        switch self {
        case .notConnected: return "SSH is not connected."
        case .unsupportedFileType: return "The remote entry has no supported file type metadata."
        case .invalidRemotePath: return "The remote path is empty or invalid."
        }
    }
}

/// SFTP adapter backed by Citadel's SFTP v3 client. Each operation owns and
/// closes its SFTP subsystem channel; file payloads are streamed in bounded
/// chunks rather than loaded entirely into memory.
public actor CitadelSFTPClient: ITermuxCoreSFTPMarker {
    private let sshClient: SSHClient
    private let chunkSize = 32 * 1024

    public init(sshClient: SSHClient) {
        self.sshClient = sshClient
    }

    public func listDirectory(at path: String) async throws -> [SFTPEntry] {
        try validate(path)
        let sftp = try await sshClient.openSFTP()
        defer { Task { try? await sftp.close() } }

        let names = try await sftp.listDirectory(atPath: path)
        return names.compactMap { item in
            let name = item.filename
            guard name != ".", name != ".." else { return nil }
            let permissions = item.attributes.permissions
            let directory = permissions.map { ($0 & 0o170000) == 0o040000 } ?? false
            let size = Int64(item.attributes.size ?? 0)
            let fullPath = path == "/" ? "/\(name)" : path.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/\(name)"
            return SFTPEntry(name: name, path: fullPath, isDirectory: directory, size: size)
        }
    }

    public func upload(localFile: URL, to remotePath: String) async throws {
        try validate(remotePath)
        let fileHandle = try FileHandle(forReadingFrom: localFile)
        defer { try? fileHandle.close() }

        let sftp = try await sshClient.openSFTP()
        do {
            try await sftp.withFile(filePath: remotePath, flags: [.write, .forceCreate]) { remoteFile in
                var offset: UInt64 = 0
                while true {
                    let data = try fileHandle.read(upToCount: self.chunkSize) ?? Data()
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
        let sftp = try await sshClient.openSFTP()
        do {
            try await sftp.withFile(filePath: remotePath, flags: .read) { remoteFile in
                let attributes = try await remoteFile.readAttributes()
                let temporaryURL = localFile.deletingLastPathComponent()
                    .appendingPathComponent(".\(localFile.lastPathComponent).itermux-download")
                FileManager.default.createFile(atPath: temporaryURL.path, contents: nil)
                let output = try FileHandle(forWritingTo: temporaryURL)
                do {
                    var offset: UInt64 = 0
                    let expectedSize = attributes.size
                    while expectedSize.map({ offset < $0 }) ?? true {
                        let remaining = expectedSize.map { UInt32(min(UInt64(self.chunkSize), $0 - offset)) } ?? UInt32(self.chunkSize)
                        let buffer = try await remoteFile.read(from: offset, length: remaining)
                        guard buffer.readableBytes > 0 else { break }
                        let data = Data(buffer.readableBytesView)
                        try output.write(contentsOf: data)
                        offset += UInt64(data.count)
                    }
                    try output.close()
                    if FileManager.default.fileExists(atPath: localFile.path) {
                        try FileManager.default.removeItem(at: localFile)
                    }
                    try FileManager.default.moveItem(at: temporaryURL, to: localFile)
                } catch {
                    try? output.close()
                    try? FileManager.default.removeItem(at: temporaryURL)
                    throw error
                }
            }
            try await sftp.close()
        } catch {
            try? await sftp.close()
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

/// Marker used to keep the concrete adapter's public API distinct from the
/// app-level SFTPClient protocol name.
public protocol ITermuxCoreSFTPMarker: Sendable {}
