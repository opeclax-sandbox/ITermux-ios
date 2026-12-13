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

    func testClearReturnsClearSignal() throws {
        let (runtime, _) = try makeRuntime()
        XCTAssertTrue(runtime.execute("clear").shouldClear)
    }
}