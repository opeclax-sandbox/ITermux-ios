import SwiftUI
import ITermuxCore

@main
struct ITermuxApp: App {
    @StateObject private var engine: TerminalEngine

    init() {
        do {
            let runtime = try LocalRuntime()
            _engine = StateObject(wrappedValue: TerminalEngine(runtime: runtime))
        } catch {
            fatalError("Unable to initialize ITermux local sandbox: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(engine)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootTabView: View {
    var body: some View {
        TabView {
            TerminalView()
                .tabItem { Label("Terminal", systemImage: "terminal") }
            FilesView()
                .tabItem { Label("Files", systemImage: "folder") }
            ConnectionsView()
                .tabItem { Label("Connections", systemImage: "network") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(Color.green)
    }
}
