// SPDX-License-Identifier: GPL-2.0-or-later

#if DEBUG
import AndariumCore
import SwiftUI

/// One writer per test guest. A new pose waits for an in-flight write instead
/// of racing it. Closing a bent phone must never leave the old fold active.
@MainActor
final class Fold8Bridge {
    private var lastWrite: Task<Void, Never>?

    func send(_ signal: Fold8Signal?, to shell: (any GuestShell)?) {
        let previous = lastWrite
        previous?.cancel()
        guard let signal, let shell else { return }
        lastWrite = Task {
            await previous?.value
            for attempt in 0..<5 {
                do {
                    try await Task.sleep(for: attempt == 0 ? .milliseconds(120) : .seconds(1))
                    let result = try await shell.run(signal.command, limit: .seconds(10))
                    if result.exitCode == 0 {
                        print("Fold8: feature=\(signal.feature.isEmpty ? "cover" : signal.feature)")
                        return
                    }
                } catch {
                    if Task.isCancelled { return }
                }
            }
            print("Fold8: could not publish the display feature")
        }
    }
}

struct Fold8SessionBridge: ViewModifier {
    let isolated: Bool
    @Environment(AppModel.self) private var model
    @State private var bridge = Fold8Bridge()

    func body(content: Content) -> some View {
        let signal = Fold8Signal(
            model.fold8Display, running: model.phase == .running(.normal), active: model.applicationActive,
            isolated: isolated)
        content
            .onChange(of: signal, initial: true) { _, next in
                bridge.send(next, to: next == nil ? nil : model.driver?.guestShell)
            }
            .onDisappear { bridge.send(nil, to: nil) }
    }
}
#endif
