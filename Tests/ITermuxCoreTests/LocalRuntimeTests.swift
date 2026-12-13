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

final class SSHHostKeyTrustTests: XCTestCase {
    func testFingerprintUsesSHA256AndIsStable() {
        let key = Data("host-key".utf8)
        let fingerprint = SSHHostKeyFingerprint.make(from: key)
        XCTAssertEqual(fingerprint, "SHA256:CfEOS9w3pHE4KlqjcQFwWyWMmyRvvPoehydyMhTxpzg")
        XCTAssertEqual(fingerprint, SSHHostKeyFingerprint.make(from: key))
    }

    func testUnknownHostIsNotAutomaticallyTrusted() {
        let decision = SSHHostKeyTrustEvaluator.evaluate(
            presented: "SHA256:new",
            previouslyTrusted: nil
        )
        XCTAssertEqual(decision, .unknown(fingerprint: "SHA256:new"))
    }

    func testMatchingFingerprintIsTrusted() {
        let decision = SSHHostKeyTrustEvaluator.evaluate(
            presented: "SHA256:known",
            previouslyTrusted: "SHA256:known"
        )
        XCTAssertEqual(decision, .trusted(fingerprint: "SHA256:known"))
    }

    func testChangedFingerprintIsReportedInsteadOfSilentlyAccepted() {
        let decision = SSHHostKeyTrustEvaluator.evaluate(
            presented: "SHA256:new",
            previouslyTrusted: "SHA256:old"
        )
        XCTAssertEqual(
            decision,
            .changed(previous: "SHA256:old", presented: "SHA256:new")
        )
    }
}
