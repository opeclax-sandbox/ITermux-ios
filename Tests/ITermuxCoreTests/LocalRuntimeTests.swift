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
