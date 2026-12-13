import XCTest
@testable import ITermuxCore

final class SSHHostKeyTrustTests: XCTestCase {
    func testFingerprintIsStableAndUsesSHA256Prefix() {
        let key = Data("host-key".utf8)
        let first = SSHHostKeyFingerprint.make(from: key)
        let second = SSHHostKeyFingerprint.make(from: key)

        XCTAssertEqual(first, second)
        XCTAssertTrue(first.hasPrefix("SHA256:"))
    }

    func testUnknownHostIsNotAutomaticallyTrusted() {
        XCTAssertEqual(
            SSHHostKeyTrustEvaluator.evaluate(presented: "SHA256:new", previouslyTrusted: nil),
            .unknown(fingerprint: "SHA256:new")
        )
    }

    func testMatchingFingerprintIsTrusted() {
        XCTAssertEqual(
            SSHHostKeyTrustEvaluator.evaluate(
                presented: "SHA256:known",
                previouslyTrusted: "SHA256:known"
            ),
            .trusted(fingerprint: "SHA256:known")
        )
    }

    func testChangedFingerprintIsReportedInsteadOfSilentlyAccepted() {
        XCTAssertEqual(
            SSHHostKeyTrustEvaluator.evaluate(
                presented: "SHA256:new",
                previouslyTrusted: "SHA256:old"
            ),
            .changed(previous: "SHA256:old", presented: "SHA256:new")
        )
    }
}

final class SSHHostValidationTests: XCTestCase {
    func testValidHostProfilePassesValidation() {
        let host = SSHHost(
            name: "Development",
            hostname: "example.com",
            port: 22,
            username: "developer",
            credentialIdentifier: "development-developer"
        )
        XCTAssertNoThrow(try host.validate())
    }

    func testRejectsInvalidPort() {
        let host = SSHHost(
            name: "Invalid",
            hostname: "example.com",
            port: 65_536,
            username: "developer",
            credentialIdentifier: "invalid"
        )
        XCTAssertThrowsError(try host.validate()) { error in
            XCTAssertEqual(error as? SSHHostValidationError, .invalidPort)
        }
    }

    func testRejectsEmptyHostname() {
        let host = SSHHost(
            name: "Invalid",
            hostname: " ",
            username: "developer",
            credentialIdentifier: "invalid"
        )
        XCTAssertThrowsError(try host.validate()) { error in
            XCTAssertEqual(error as? SSHHostValidationError, .emptyHostname)
        }
    }
}
