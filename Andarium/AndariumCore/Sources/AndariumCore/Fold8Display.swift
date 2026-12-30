// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation
import GuestHostCore

#if DEBUG
/// One guest display and its placement on the physical folding screen. A forced
/// pose changes the former only: the display must still fit the glass in use.
public struct Fold8Display: Equatable, Sendable {
    public let pose: FoldPose
    public let pixelSize: CGSize
    public let dotsPerInch: Int
    public let plan: SessionPlan
    public let overridesPose: Bool

    public var scale: GuestDisplayScale {
        .factor(Double(dotsPerInch) / GuestDisplayLayout.baselineDotsPerInch)
    }

    /// Home's readout. Choose the middle of each pixel so that converting
    /// fractional points back to pixels rounds down to the exact mode.
    public var layout: GuestDisplayLayout? {
        let pointsPerPixel = GuestDisplayLayout.baselineDotsPerInch / Double(dotsPerInch)
        let points = CGSize(
            width: (pixelSize.width + 0.5) * pointsPerPixel,
            height: (pixelSize.height + 0.5) * pointsPerPixel)
        return GuestDisplayLayout(scale: scale, points: points, nativeScale: 1)
    }

    public init?(_ reading: FoldReading, forcedPose: String? = nil, density: Int? = nil, halfSize: Bool = false) {
        guard reading.hinge != nil else { return nil }
        let requested: FoldPose? =
            switch forcedPose {
            case "cover": .cover
            case "flat": .upright(bent: false)
            case "book": .upright(bent: true)
            case "tabletop": .turned(bent: true)
            default: nil
            }
        overridesPose = requested != nil
        pose = requested ?? reading.pose
        let native: CGSize
        switch pose {
        case .plain: return nil
        case .cover: native = CGSize(width: 1248, height: 1972)
        case .upright: native = CGSize(width: 2448, height: 1848)
        case .turned: native = CGSize(width: 1848, height: 2448)
        }
        // Android density from the Fold8 measurements, adjustable to another
        // Android configuration. Panel pixels per inch do not set this.
        let dpi = density.flatMap { (160...640).contains($0) ? $0 : nil } ?? 420
        // Halve pixels and density together so that all dp dimensions stay exact.
        // A custom density that cannot be halved exactly keeps the native panel.
        let divisor = halfSize && dpi.isMultiple(of: 2) && dpi >= 320 ? 2 : 1
        dotsPerInch = dpi / divisor
        pixelSize = CGSize(width: native.width / CGFloat(divisor), height: native.height / CGFloat(divisor))

        // Keep the cover's separate key rail. On the inner display use
        // the edge keys even at a desk: Android owns both halves.
        var host = reading
        if case .turned = host.pose { host.division?.isActive = false }
        guard var session = SessionPlan(host, area: .safeArea) else { return nil }
        var room = session.guest
        if session.keys == .edge {
            // Closed keys can be dragged to either side of the screen.
            let inset = ClosedKeysPlacement.size.width
            guard room.width > 2 * inset else { return nil }
            room = room.insetBy(dx: inset, dy: 0)
        }

        // The home indicator can make the safe area asymmetric. Centre
        // the virtual crease on the physical one, including while flat.
        var centre = CGPoint(x: room.midX, y: room.midY)
        if let band = reading.division?.frame {
            if case .upright = reading.pose {
                centre.x = band.midX
            } else {
                centre.y = band.midY
            }
        }
        let width = 2 * min(centre.x - room.minX, room.maxX - centre.x)
        let height = 2 * min(centre.y - room.minY, room.maxY - centre.y)
        let fit = min(width / pixelSize.width, height / pixelSize.height)
        guard fit.isFinite, fit > 0 else { return nil }
        let size = CGSize(width: pixelSize.width * fit, height: pixelSize.height * fit)
        session.guest = CGRect(
            x: centre.x - size.width / 2, y: centre.y - size.height / 2, width: size.width, height: size.height)
        plan = session
    }
}
#endif
