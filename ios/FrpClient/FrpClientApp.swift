import SwiftUI

@main
struct FrpClientApp: App {
    @StateObject private var controller = FrpClientApp.makeController()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("frpcAppearance") private var appearance = "system"

    static func makeController() -> FrpcController {
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--frpc-ui-fixture") {
            return FrpcUIFixture.makeController()
        }
        #endif
        return FrpcController()
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                ContentView()
                    .tabItem { Label("连接", systemImage: "point.3.connected.trianglepath.dotted") }
                SettingsView()
                    .tabItem { Label("设置", systemImage: "gearshape") }
            }
            .environmentObject(controller)
            .environmentObject(controller.keepAlive)
            .tint(AppTheme.accent)
            .preferredColorScheme(AppTheme.scheme(appearance))
            #if DEBUG && targetEnvironment(simulator)
            .environment(\.dynamicTypeSize, ProcessInfo.processInfo.arguments.contains("--frpc-ui-large-type") ? .accessibility3 : .large)
            #endif
            .onChange(of: scenePhase) { phase in
                if phase == .active {
                    controller.keepAlive.refreshStatus()
                    controller.refreshOnForeground()
                }
            }
        }
    }
}
