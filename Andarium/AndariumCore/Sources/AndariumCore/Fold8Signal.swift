// SPDX-License-Identifier: GPL-2.0-or-later

#if DEBUG
/// A fold across a seamless panel has no thickness. Android's window extensions
/// consume a line in natural display pixels, not the host's reserved margins.
/// The cover has no line. A flat inner panel still reports a folding feature.
public struct Fold8Signal: Equatable, Sendable {
    public let feature: String

    public init?(_ display: Fold8Display?, running: Bool, active: Bool, isolated: Bool) {
        guard running, active, isolated, let display else { return nil }
        let width = Int(display.pixelSize.width)
        let height = Int(display.pixelSize.height)
        let state = display.pose.spreads ? "half-opened" : "flat"
        switch display.pose {
        case .plain: return nil
        case .cover: feature = ""
        case .upright: feature = "fold-[\(width / 2),0,\(width / 2),\(height)]-\(state)"
        case .turned: feature = "fold-[0,\(height / 2),\(width),\(height / 2)]-\(state)"
        }
    }

    /// Only constants and dimensions of known panels enter a guest command.
    public var command: String {
        if feature.isEmpty { return "settings delete global display_features" }
        return "settings put global display_features '\(feature)'"
    }
}
#endif
