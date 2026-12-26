import Foundation
import EronApple
import SwiftUI

struct ChaosView: View {
    var body: some View {
        NavigationStack {
            List {
                Button("Pay with expired session") {
                    EronSDK.breadcrumb("Chaos: pay with expired session")
                    CartView().pay()
                }
                Button("Sync inventory in background") {
                    EronSDK.breadcrumb("Chaos: sync inventory")
                    let thread = Thread { _ = NSMutableArray().object(at: 3) }
                    thread.name = "inventory-sync"
                    thread.start()
                }
                Button("Load reviews (async)") {
                    EronSDK.breadcrumb("Chaos: load reviews")
                    Task.detached { await loadReviews() }
                }
                Button("Freeze checkout (hang)") {
                    EronSDK.breadcrumb("Chaos: freeze checkout")
                    Thread.sleep(forTimeInterval: 8)
                }
                Button("Report handled error") {
                    EronSDK.breadcrumb("Chaos: report handled error")
                    EronSDK.report(CouponError.serviceUnavailable(status: 500))
                }
            }
            .navigationTitle("Chaos")
        }
        .onAppear { EronSDK.screen("Chaos") }
    }
}

/// Traps inside a Swift async function, to show how the trace unwinds through async frames.
private func loadReviews() async {
    try? await Task.sleep(nanoseconds: 100_000_000)
    let reviews: [Review] = []
    _ = reviews[0]
}
