import SwiftUI
import MapKit

/// Decides where the live map's controls go, and which part of the map stays clear of them,
/// from the space available rather than from the device or its orientation.
struct LiveMapLayout: Equatable {
    /// Size of the full-bleed map, including the area under the safe area insets.
    let mapSize: CGSize
    /// Area the controls may use, in the safe area's coordinate space. Never crosses an active fold.
    let panelArea: CGRect
    let panelWidth: CGFloat
    /// Whether the panel sits beside the focused part of the map (`true`) or above or below it.
    let isSideBySide: Bool
    /// Whether details go at the bottom of the panel area, below the focused part of the map.
    let isPanelAtBottom: Bool
    /// Where on the map a selected stop or bus should appear so the panel doesn't cover it.
    let focus: UnitPoint

    private static let margin: CGFloat = 16

    /// - Parameter fold: Frame of the active fold in the safe area's coordinate space, or `nil` when there isn't one.
    init(size: CGSize, safeArea: EdgeInsets, fold: CGRect? = nil) {
        mapSize = CGSize(
            width: size.width + safeArea.leading + safeArea.trailing,
            height: size.height + safeArea.top + safeArea.bottom
        )
        var area = CGRect(origin: .zero, size: size)
        if let fold {
            isSideBySide = fold.height > fold.width
            if isSideBySide {
                area.size.width = min(max(fold.minX, 0), size.width)
            } else {
                area.size.height = min(max(fold.minY, 0), size.height)
            }
        } else {
            isSideBySide = size.width > size.height
        }
        panelArea = area
        isPanelAtBottom = !isSideBySide && fold == nil
        panelWidth = max(0, min(area.width - Self.margin * 2, isSideBySide ? 420 : 560))

        if isSideBySide, mapSize.width > 0 {
            let clearStart = safeArea.leading + (fold?.maxX ?? Self.margin + panelWidth)
            let clearEnd = safeArea.leading + size.width
            focus = UnitPoint(x: (clearStart + clearEnd) / 2 / mapSize.width, y: 0.5)
        } else {
            focus = UnitPoint(x: 0.5, y: isPanelAtBottom ? 0.3 : 0.78)
        }
    }

    init(proxy: GeometryProxy) {
        var fold: CGRect?
        if #available(iOS 27.1, *),
           let region = proxy.reservedRegions(kind: .division).first(where: \.isActive) {
            let frame = region.frame, margins = region.margins
            fold = CGRect(
                x: frame.minX - margins.leading,
                y: frame.minY - margins.top,
                width: frame.width + margins.leading + margins.trailing,
                height: frame.height + margins.top + margins.bottom
            )
        }
        self.init(size: proxy.size, safeArea: proxy.safeAreaInsets, fold: fold)
    }

    /// Region with the given span that shows `coordinate` at `focus` instead of at the centre of the map.
    func region(focusing coordinate: CLLocationCoordinate2D, span: MKCoordinateSpan) -> MKCoordinateRegion {
        let longitudeScale = cos(coordinate.latitude * .pi / 180)
        guard mapSize.width > 0, mapSize.height > 0, longitudeScale > 0,
              span.latitudeDelta > 0, span.longitudeDelta > 0 else {
            return MKCoordinateRegion(center: coordinate, span: span)
        }
        // The map fits the whole span into its bounds, so the tighter axis sets the scale.
        let pointsPerDegree = min(
            mapSize.height / span.latitudeDelta,
            mapSize.width / (span.longitudeDelta * longitudeScale)
        )
        let center = CLLocationCoordinate2D(
            latitude: coordinate.latitude + (focus.y - 0.5) * mapSize.height / pointsPerDegree,
            longitude: coordinate.longitude - (focus.x - 0.5) * mapSize.width / (pointsPerDegree * longitudeScale)
        )
        return MKCoordinateRegion(center: center, span: span)
    }
}
