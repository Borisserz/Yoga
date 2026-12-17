import Foundation
import Network
import Observation

/// Lightweight connectivity observer powered by `NWPathMonitor` for Cloud AI fallback notices.
@MainActor
@Observable
final class NetworkMonitor {
    static let shared = NetworkMonitor()

    private(set) var isConnected: Bool = true
    private(set) var isExpensive: Bool = false
    private(set) var isConstrained: Bool = false

    private nonisolated let monitor: NWPathMonitor
    private nonisolated let queue = DispatchQueue(label: "yoga.network.monitor")

    init() {
        let pathMonitor = NWPathMonitor()
        self.monitor = pathMonitor
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let connected = (path.status == .satisfied)
            let expensive = path.isExpensive
            let constrained = path.isConstrained
            Task { @MainActor [weak self] in
                self?.apply(connected: connected, expensive: expensive, constrained: constrained)
            }
        }
        pathMonitor.start(queue: queue)
    }

    nonisolated deinit {
        monitor.cancel()
    }

    private func apply(connected: Bool, expensive: Bool, constrained: Bool) {
        isConnected = connected
        isExpensive = expensive
        isConstrained = constrained
    }
}
