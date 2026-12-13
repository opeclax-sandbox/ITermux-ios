import XCTest
@testable import ITermuxCore

@MainActor
final class MCPRuntimeToolRouterTests: XCTestCase {
    private func makeRuntime() throws -> LocalRuntime {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ITermux-MCP-\(UUID().uuidString)", isDirectory: true)
        return try LocalRuntime(rootURL: root)
    }

    private func field(_ key: String, in result: MCPToolCallResult) -> MCPJSONValue? {
        result.structuredContent?.objectValue?[key]
    }

    func testPublishesAllExpectedToolNames() {
        let names = Set(MCPRuntimeToolRouter.toolDefinitions.map(\.name))
        XCTAssertEqual(names.count, 18)
        XCTAssertTrue(names.contains("terminal_execute"))
        XCTAssertTrue(names.contains("file_write"))
        XCTAssertTrue(names.contains("runtime_status"))
        XCTAssertTrue(names.contains("network_status"))
    }

    func testTerminalCommandUsesExistingSandboxedRuntime() async throws {
        let runtime = try makeRuntime()
        let router = MCPRuntimeToolRouter(runtime: runtime)

        let result = await router.callTool(name: "terminal_execute", arguments: [
            "command": .string("pwd")
        ])

        XCTAssertEqual(result.isError, false)
        XCTAssertEqual(field("cwd", in: result)?.stringValue, "/")
    }

    func testMutatingTerminalCommandRequiresApproval() async throws {
        let runtime = try makeRuntime()
        let router = MCPRuntimeToolRouter(runtime: runtime)

        let denied = await router.callTool(name: "terminal_execute", arguments: [
            "command": .string("touch denied.txt")
        ])
        XCTAssertEqual(denied.isError, true)
        XCTAssertFalse(FileManager.default.fileExists(atPath: runtime.rootURL.appendingPathComponent("denied.txt").path))

        let approvedRouter = MCPRuntimeToolRouter(runtime: runtime, approvalHandler: { _, _ in true })
        let approved = await approvedRouter.callTool(name: "terminal_execute", arguments: [
            "command": .string("touch approved.txt")
        ])
        XCTAssertEqual(approved.isError, false)
        XCTAssertTrue(FileManager.default.fileExists(atPath: runtime.rootURL.appendingPathComponent("approved.txt").path))
    }

    func testFileCRUDRoutesThroughLocalRuntimeAndApproval() async throws {
        let runtime = try makeRuntime()
        let router = MCPRuntimeToolRouter(runtime: runtime, approvalHandler: { _, _ in true })

        let created = await router.callTool(name: "file_create", arguments: ["path": .string("notes.txt")])
        XCTAssertEqual(created.isError, false)

        let written = await router.callTool(name: "file_write", arguments: [
            "path": .string("notes.txt"),
            "content": .string("hello ITermux")
        ])
        XCTAssertEqual(written.isError, false)

        let read = await router.callTool(name: "file_read", arguments: ["path": .string("notes.txt")])
        XCTAssertEqual(field("content", in: read)?.stringValue, "hello ITermux")

        let renamed = await router.callTool(name: "file_rename", arguments: [
            "path": .string("notes.txt"),
            "new_name": .string("renamed.txt")
        ])
        XCTAssertEqual(renamed.isError, false)

        let deleted = await router.callTool(name: "file_delete", arguments: ["path": .string("renamed.txt")])
        XCTAssertEqual(deleted.isError, false)
        XCTAssertFalse(FileManager.default.fileExists(atPath: runtime.rootURL.appendingPathComponent("renamed.txt").path))
    }

    func testRejectsSandboxEscape() async throws {
        let runtime = try makeRuntime()
        let router = MCPRuntimeToolRouter(runtime: runtime)

        let result = await router.callTool(name: "file_read", arguments: [
            "path": .string("../outside.txt")
        ])

        XCTAssertEqual(result.isError, true)
    }

    func testLogicalSessionsHaveBoundedBufferedOutput() async throws {
        let runtime = try makeRuntime()
        let router = MCPRuntimeToolRouter(runtime: runtime)

        let created = await router.callTool(name: "terminal_create_session", arguments: [:])
        guard let sessionID = field("session_id", in: created)?.stringValue else {
            return XCTFail("Expected a session ID")
        }

        let executed = await router.callTool(name: "terminal_execute", arguments: [
            "command": .string("echo hello"),
            "session_id": .string(sessionID)
        ])
        XCTAssertEqual(executed.isError, false)

        let output = await router.callTool(name: "terminal_get_output", arguments: [
            "session_id": .string(sessionID),
            "offset": .number(0)
        ])
        XCTAssertEqual(field("output", in: output), .array([.string("hello")]))
    }

    func testRuntimeToggleOnlyControlsToolDispatch() async throws {
        let runtime = try makeRuntime()
        let router = MCPRuntimeToolRouter(runtime: runtime)

        let stopped = await router.callTool(name: "runtime_stop", arguments: [:])
        XCTAssertEqual(field("enabled", in: stopped), .bool(false))

        let blocked = await router.callTool(name: "terminal_execute", arguments: [
            "command": .string("pwd")
        ])
        XCTAssertEqual(blocked.isError, true)

        let started = await router.callTool(name: "runtime_start", arguments: [:])
        XCTAssertEqual(field("enabled", in: started), .bool(true))
    }

    func testUnavailableCapabilitiesFailExplicitly() async throws {
        let runtime = try makeRuntime()
        let router = MCPRuntimeToolRouter(runtime: runtime)

        let packages = await router.callTool(name: "runtime_list_packages", arguments: [:])
        let network = await router.callTool(name: "network_status", arguments: [:])

        XCTAssertEqual(packages.isError, true)
        XCTAssertEqual(network.isError, true)
    }
}
