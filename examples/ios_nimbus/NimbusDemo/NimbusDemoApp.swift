import EronApple
import SwiftUI

@main
struct NimbusDemoApp: App {
    init() {
        let info = Bundle.main.infoDictionary ?? [:]
        func value(_ key: String) -> String { info[key] as? String ?? "" }
        do {
            try EronSDK.start(config: EronConfig(
                endpoint: value("EronEndpoint"), appToken: value("EronAppToken"),
                appVersion: value("CFBundleShortVersionString"), commitSha: value("EronCommitSha")))
        } catch {
            // The error type only: the config holds the token.
            print("ERON start failed: \(type(of: error)) \(error is EronStartError ? "\(error)" : "")")
        }
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                CatalogueView().tabItem { Label("Catalogue", systemImage: "square.grid.2x2") }
                CartView().tabItem { Label("Cart", systemImage: "cart") }
                ChaosView().tabItem { Label("Chaos", systemImage: "bolt") }
            }
        }
    }
}
