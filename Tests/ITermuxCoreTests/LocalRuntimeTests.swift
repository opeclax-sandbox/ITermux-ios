import XCTest
@testable import ITermuxCore

@MainActor
final class LocalRuntimeTests: XCTestCase {
    private func makeRuntime() throws -> (LocalRuntime, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let runtime = try LocalRuntime(rootURL: root)
        return (runtime, root)
    }

    func testPwdAndMkdir() throws {
        let (runtime, _) = try makeRuntime()
        XCTAssertEqual(runtime.execute("pwd").output, ["/"])
        XCTAssertEqual(runtime.execute("mkdir docs").exitCode, 0)
        XCTAssertEqual(runtime.execute("ls").output, ["docs"])
    }

    func testCdWithoutArgumentReturnsToSandboxRoot() throws {
        let (runtime, _) = try makeRuntime()
        XCTAssertEqual(runtime.execute("mkdir docs").exitCode, 0)
        XCTAssertEqual(runtime.execute("cd docs").exitCode, 0)
        XCTAssertEqual(runtime.promptPath, "/docs")
        XCTAssertEqual(runtime.execute("cd").exitCode, 0)
        XCTAssertEqual(runtime.promptPath, "/")
    }

    func testTouchAndCat() throws {
        let (runtime, _) = try makeRuntime()
        XCTAssertEqual(runtime.execute("touch hello.txt").exitCode, 0)
        XCTAssertEqual(runtime.execute("cat missing.txt").exitCode, 1)
    }

    func testFilesUIOperationsShareTerminalFilesystem() throws {
        let (runtime, _) = try makeRuntime()
        try runtime.createDirectory(named: "workspace", in: runtime.rootURL)
        let folder = runtime.rootURL.appendingPathComponent("workspace", isDirectory: true)
        try runtime.createFile(named: "notes.txt", in: folder)
        let file = folder.appendingPathComponent("notes.txt")
        try runtime.writeTextFile("hello from Files", at: file)
        XCTAssertEqual(runtime.execute("cat workspace/notes.txt").output, ["hello from Files"])
        try runtime.renameItem(at: file, to: "renamed.txt")
        XCTAssertEqual(runtime.execute("cat workspace/renamed.txt").output, ["hello from Files"])
        try runtime.removeItem(at: folder.appendingPathComponent("renamed.txt"))
        XCTAssertEqual(runtime.execute("ls workspace").output, [])
    }

    func testFilesBrowserDirectoryChangeUpdatesTerminalWorkingDirectory() throws {
        let (runtime, _) = try makeRuntime()
        try runtime.createDirectory(named: "workspace", in: runtime.rootURL)
        try runtime.changeDirectory(to: runtime.rootURL.appendingPathComponent("workspace", isDirectory: true))
        XCTAssertEqual(runtime.execute("pwd").output, ["/workspace"])
    }


    func testFileTransferRejectsOversizedExportBeforeReadingBytes() throws {
        let (runtime, root) = try makeRuntime()
        let file = root.appendingPathComponent("large.bin")
        XCTAssertTrue(FileManager.default.createFile(atPath: file.path, contents: Data()))
        let handle = try FileHandle(forWritingTo: file)
        try handle.truncate(atOffset: UInt64(LocalRuntime.maxFileTransferBytes + 1))
        try handle.close()

        XCTAssertThrowsError(try runtime.readFileData(at: file)) { error in
            XCTAssertTrue(error.localizedDescription.contains("20 MB"))
        }
    }

    func testFileTransferRejectsOversizedImportData() throws {
        let (runtime, _) = try makeRuntime()
        let oversized = Data(count: LocalRuntime.maxFileTransferBytes + 1)

        XCTAssertThrowsError(try runtime.writeFileData(oversized, named: "large.bin", in: runtime.rootURL)) { error in
            XCTAssertTrue(error.localizedDescription.contains("20 MB"))
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: runtime.rootURL.appendingPathComponent("large.bin").path))
    }

    func testFilesAPIRejectsPathsOutsideSandbox() throws {
        let (runtime, _) = try makeRuntime()
        let outside = FileManager.default.temporaryDirectory.appendingPathComponent("outside.txt")
        XCTAssertThrowsError(try runtime.readTextFile(at: outside))
        XCTAssertThrowsError(try runtime.removeItem(at: runtime.rootURL))
    }

    func testRejectsTraversal() throws {
        let (runtime, _) = try makeRuntime()
        let result = runtime.execute("cat ../outside.txt")
        XCTAssertEqual(result.exitCode, 1)
        XCTAssertTrue(result.error?.contains("outside") == true)
    }

    func testDirectoryRenameKeepsCurrentDirectoryInsideRenamedFolder() throws {
        let (runtime, _) = try makeRuntime()
        try runtime.createDirectory(named: "workspace", in: runtime.rootURL)
        let workspace = runtime.rootURL.appendingPathComponent("workspace", isDirectory: true)
        try runtime.createDirectory(named: "nested", in: workspace)
        try runtime.changeDirectory(to: workspace.appendingPathComponent("nested", isDirectory: true))

        try runtime.renameItem(at: workspace, to: "renamed")

        XCTAssertEqual(runtime.promptPath, "/renamed/nested")
        XCTAssertEqual(runtime.execute("pwd").output, ["/renamed/nested"])
    }

    func testRemovingCurrentDirectoryReturnsToSandboxRoot() throws {
        let (runtime, _) = try makeRuntime()
        try runtime.createDirectory(named: "workspace", in: runtime.rootURL)
        let workspace = runtime.rootURL.appendingPathComponent("workspace", isDirectory: true)
        try runtime.changeDirectory(to: workspace)

        try runtime.removeItem(at: workspace)

        XCTAssertEqual(runtime.currentDirectory, runtime.rootURL)
        XCTAssertEqual(runtime.execute("pwd").output, ["/"])
    }

    func testCreateOperationsRejectPathComponentsAndTraversal() throws {
        let (runtime, _) = try makeRuntime()
        for invalidName in ["", ".", "..", "../escape", "nested/file", "nested\\file"] {
            XCTAssertThrowsError(try runtime.createFile(named: invalidName, in: runtime.rootURL), "Expected rejection for: \(invalidName)")
            XCTAssertThrowsError(try runtime.createDirectory(named: invalidName, in: runtime.rootURL), "Expected rejection for: \(invalidName)")
        }
    }

    func testFilesListingSkipsSymbolicLinksAndKeepsNormalEntriesVisible() throws {
        let (runtime, root) = try makeRuntime()
        try runtime.createFile(named: "visible.txt", in: root)
        let outside = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try Data("outside".utf8).write(to: outside)
        defer { try? FileManager.default.removeItem(at: outside) }

        let link = root.appendingPathComponent("outside-link.txt")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)

        let entries = try runtime.listDirectory(at: root)
        XCTAssertEqual(entries.map(\.name), ["visible.txt"])
        XCTAssertThrowsError(try runtime.readTextFile(at: link))
    }

    func testTerminalCreatedFileAppearsInFilesListing() throws {
        let (runtime, _) = try makeRuntime()
        XCTAssertEqual(runtime.execute("touch from-terminal.txt").exitCode, 0)

        let entries = try runtime.listDirectory(at: runtime.rootURL)
        XCTAssertEqual(entries.map(\.name), ["from-terminal.txt"])
    }

    func testTerminalMoveRebasesWorkingDirectoryWhenMovingParentFolder() throws {
        let (runtime, _) = try makeRuntime()
        XCTAssertEqual(runtime.execute("mkdir workspace").exitCode, 0)
        let workspace = runtime.rootURL.appendingPathComponent("workspace", isDirectory: true)
        try runtime.createDirectory(named: "nested", in: workspace)
        try runtime.changeDirectory(to: workspace.appendingPathComponent("nested", isDirectory: true))

        let result = runtime.execute("mv workspace archived")

        XCTAssertEqual(result.exitCode, 0)
        XCTAssertEqual(runtime.execute("pwd").output, ["/archived/nested"])
    }

    func testTerminalMoveUpdatesWorkingDirectoryWhenMovingCurrentFolder() throws {
        let (runtime, _) = try makeRuntime()
        XCTAssertEqual(runtime.execute("mkdir workspace").exitCode, 0)
        try runtime.changeDirectory(to: runtime.rootURL.appendingPathComponent("workspace", isDirectory: true))

        let result = runtime.execute("mv workspace renamed")

        XCTAssertEqual(result.exitCode, 0)
        XCTAssertEqual(runtime.execute("pwd").output, ["/renamed"])
    }

    func testTerminalRemoveParentFolderResetsWorkingDirectory() throws {
        let (runtime, _) = try makeRuntime()
        XCTAssertEqual(runtime.execute("mkdir workspace").exitCode, 0)
        let workspace = runtime.rootURL.appendingPathComponent("workspace", isDirectory: true)
        try runtime.createDirectory(named: "nested", in: workspace)
        try runtime.changeDirectory(to: workspace.appendingPathComponent("nested", isDirectory: true))

        let result = runtime.execute("rm -r workspace")

        XCTAssertEqual(result.exitCode, 0)
        XCTAssertEqual(runtime.execute("pwd").output, ["/"])
    }

    func testClearReturnsClearSignal() throws {
        let (runtime, _) = try makeRuntime()
        XCTAssertTrue(runtime.execute("clear").shouldClear)
    }
}
