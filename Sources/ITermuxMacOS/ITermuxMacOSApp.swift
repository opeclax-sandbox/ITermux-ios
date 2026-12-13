import AppKit
import SwiftUI
import ITermuxCore

@MainActor
final class ITermuxAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}

@main
struct ITermuxMacOSApp: App {
    @NSApplicationDelegateAdaptor(ITermuxAppDelegate.self) private var appDelegate
    @StateObject private var engine: TerminalEngine

    init() {
        do {
            let runtime = try LocalRuntime()
            _engine = StateObject(wrappedValue: TerminalEngine(runtime: runtime))
        } catch {
            fatalError("Unable to initialize ITermux shared runtime: \\(error)")
        }
    }

    var body: some Scene {
        WindowGroup("ITermux") {
            ContentView()
                .environmentObject(engine)
                .frame(minWidth: 760, minHeight: 480)
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Terminal") {
                Button("Interrupt Shell") {
                    NotificationCenter.default.post(name: .itermuxInterruptShell, object: nil)
                }
                .keyboardShortcut(".", modifiers: [.control])
                Button("Shell Help") {
                    NotificationCenter.default.post(name: .itermuxShowShellHelp, object: nil)
                }
                .keyboardShortcut("?", modifiers: [.command])
            }
        }
        Settings {
            SettingsView()
        }
    }
}

extension Notification.Name {
    static let itermuxInterruptShell = Notification.Name("ITermux.InterruptShell")
    static let itermuxShowShellHelp = Notification.Name("ITermux.ShowShellHelp")
}
