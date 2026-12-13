import XCTest
@testable import ITermuxCore

final class CommandParserTests: XCTestCase {
    func testSplitsSimpleArguments() throws {
        XCTAssertEqual(try CommandParser.tokenize("mkdir notes"), ["mkdir", "notes"])
    }

    func testPreservesQuotedWhitespace() throws {
        XCTAssertEqual(try CommandParser.tokenize("echo \"hello world\""), ["echo", "hello world"])
    }

    func testSupportsEscapedSpaces() throws {
        XCTAssertEqual(try CommandParser.tokenize("touch hello\\ world.txt"), ["touch", "hello world.txt"])
    }

    func testRejectsUnterminatedQuote() {
        XCTAssertThrowsError(try CommandParser.tokenize("echo 'unfinished"))
    }
}
