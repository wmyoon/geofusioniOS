import SwiftUI

struct GeoMapCanvasView: View {
    let scope: GeoScope
    let units: [GeoUnitRecord]
    let targetUnit: GeoUnitRecord?
    let showTarget: Bool
    let readOnly: Bool
    let showLabels: Bool
    @Binding var guessedPoint: Point?

    var body: some View {
        GeometryReader { proxy in
            let rect = proxy.frame(in: .local)
            let projector = MapProjector(scope: scope, units: units)

            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.secondarySystemBackground))

                Canvas { context, size in
                    let canvasRect = CGRect(origin: .zero, size: size)
                    drawGraticule(context: &context, rect: canvasRect, projector: projector)
                    drawBoundaries(context: &context, rect: canvasRect, projector: projector)
                    if showTarget, let targetUnit {
                        drawHighlight(unit: targetUnit, context: &context, rect: canvasRect, projector: projector)
                    }
                }

                if showLabels {
                    ForEach(units) { unit in
                        let label = unit.nameLocal?.isEmpty == false ? unit.nameLocal! : unit.name
                        let labelPoint = unit.labelPoint ?? unit.centroid
                        let anchor = projector.project(point: labelPoint, in: rect)
                        Text(label)
                            .font(.caption2)
                            .lineLimit(1)
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 3)
                            .padding(.vertical, 1)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 4))
                            .position(anchor)
                    }
                }

                if let guess = guessedPoint {
                    marker(color: .red)
                        .position(projector.project(point: guess, in: rect))
                        .accessibilityLabel("Guess marker")
                }

                if showTarget, let targetUnit {
                    marker(color: .green)
                        .position(projector.project(point: targetUnit.centroid, in: rect))
                        .accessibilityLabel("Target marker")
                }
            }
            .contentShape(Rectangle())
            .gesture(readOnly ? nil : DragGesture(minimumDistance: 0)
                .onEnded { value in
                    guessedPoint = projector.unproject(point: value.location, in: rect)
                }
            )
            .accessibilityLabel(readOnly ? "Read-only map" : "Interactive map")
        }
    }

    private func marker(color: Color) -> some View {
        ZStack {
            Circle()
                .fill(color)
                .frame(width: 12, height: 12)
            Circle()
                .stroke(.white, lineWidth: 2)
                .frame(width: 12, height: 12)
        }
    }

    private func drawGraticule(context: inout GraphicsContext, rect: CGRect, projector: MapProjector) {
        for lat in stride(from: -60.0, through: 60.0, by: 30.0) {
            var path = Path()
            for lon in stride(from: -180.0, through: 180.0, by: 5.0) {
                let point = projector.project(point: Point(lat: lat, lng: lon), in: rect)
                if lon == -180 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
            context.stroke(path, with: .color(.secondary.opacity(0.2)), lineWidth: 0.6)
        }

        for lon in stride(from: -180.0, through: 180.0, by: 30.0) {
            var path = Path()
            for lat in stride(from: -85.0, through: 85.0, by: 5.0) {
                let point = projector.project(point: Point(lat: lat, lng: lon), in: rect)
                if lat == -85 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
            context.stroke(path, with: .color(.secondary.opacity(0.2)), lineWidth: 0.6)
        }
    }

    private func drawBoundaries(context: inout GraphicsContext, rect: CGRect, projector: MapProjector) {
        let path = cachedBoundaryPath(rect: rect, projector: projector)
        context.stroke(path, with: .color(.primary.opacity(0.45)), lineWidth: 0.8)
    }

    private func drawHighlight(unit: GeoUnitRecord, context: inout GraphicsContext, rect: CGRect, projector: MapProjector) {
        let path = cachedHighlightPath(unit: unit, rect: rect, projector: projector)
        context.stroke(path, with: .color(.orange), lineWidth: 2)
    }

    private func cachedBoundaryPath(rect: CGRect, projector: MapProjector) -> Path {
        let key = "map-boundary|\(scope.rawValue)|\(datasetSignature())|\(projector.cacheKey)|\(quantizedSizeKey(rect: rect))"
        let cgPath = GeometryPathCache.shared.cgPath(forKey: key) {
            buildBoundaryPathUncached(rect: rect, projector: projector).cgPath
        }
        return Path(cgPath)
    }

    private func buildBoundaryPathUncached(rect: CGRect, projector: MapProjector) -> Path {
        var path = Path()
        for unit in units {
            for polygon in unit.geometry.coordinates {
                for ring in polygon where ring.count >= 2 {
                    appendProjectedRing(ring, to: &path, rect: rect, projector: projector)
                }
            }
        }
        return path
    }

    private func cachedHighlightPath(unit: GeoUnitRecord, rect: CGRect, projector: MapProjector) -> Path {
        let key = "map-highlight|\(unit.id)|\(projector.cacheKey)|\(quantizedSizeKey(rect: rect))"
        let cgPath = GeometryPathCache.shared.cgPath(forKey: key) {
            buildHighlightPathUncached(unit: unit, rect: rect, projector: projector).cgPath
        }
        return Path(cgPath)
    }

    private func buildHighlightPathUncached(unit: GeoUnitRecord, rect: CGRect, projector: MapProjector) -> Path {
        var path = Path()
        for polygon in unit.geometry.coordinates {
            for ring in polygon where ring.count >= 2 {
                var previous: CGPoint?
                for (index, point) in ring.enumerated() {
                    let projected = projector.project(point: point, in: rect)
                    if index == 0 || (previous.map { abs($0.x - projected.x) > rect.width * 0.5 } ?? false) {
                        path.move(to: projected)
                    } else {
                        path.addLine(to: projected)
                    }
                    previous = projected
                }
            }
        }
        return path
    }

    private func appendProjectedRing(_ ring: [Point], to path: inout Path, rect: CGRect, projector: MapProjector) {
        var previous: CGPoint?
        for (index, point) in ring.enumerated() {
            let projected = projector.project(point: point, in: rect)
            if index == 0 || (previous.map { abs($0.x - projected.x) > rect.width * 0.5 } ?? false) {
                path.move(to: projected)
            } else {
                path.addLine(to: projected)
            }
            previous = projected
        }
    }

    private func quantizedSizeKey(rect: CGRect) -> String {
        let w = Int((rect.width * 2).rounded())
        let h = Int((rect.height * 2).rounded())
        return "\(w)x\(h)"
    }

    private func datasetSignature() -> String {
        var hasher = Hasher()
        hasher.combine(scope.rawValue)
        hasher.combine(units.count)
        for unit in units {
            hasher.combine(unit.id)
            hasher.combine(unit.geometry.type.rawValue)
            hasher.combine(unit.geometry.coordinates.count)
        }
        return String(hasher.finalize())
    }
}

private struct MapProjector {
    private let minLat: Double
    private let maxLat: Double
    private let minLng: Double
    private let maxLng: Double

    init(scope: GeoScope, units: [GeoUnitRecord]) {
        if scope == .world || units.isEmpty {
            minLat = -85
            maxLat = 85
            minLng = -180
            maxLng = 180
        } else {
            var loLat = Double.greatestFiniteMagnitude
            var hiLat = -Double.greatestFiniteMagnitude
            var loLng = Double.greatestFiniteMagnitude
            var hiLng = -Double.greatestFiniteMagnitude

            for unit in units {
                if let bounds = GeometryMath.bounds(for: unit.geometry) {
                    loLat = min(loLat, bounds.minLat)
                    hiLat = max(hiLat, bounds.maxLat)
                    loLng = min(loLng, bounds.minLng)
                    hiLng = max(hiLng, bounds.maxLng)
                }
            }

            if loLat.isFinite, hiLat.isFinite, loLng.isFinite, hiLng.isFinite {
                minLat = loLat - 2
                maxLat = hiLat + 2
                minLng = loLng - 2
                maxLng = hiLng + 2
            } else {
                minLat = 15
                maxLat = 55
                minLng = 70
                maxLng = 140
            }
        }
    }

    func project(point: Point, in rect: CGRect) -> CGPoint {
        let xRatio = (point.lng - minLng) / max(maxLng - minLng, 1e-6)
        let yRatio = (point.lat - minLat) / max(maxLat - minLat, 1e-6)

        let x = rect.minX + rect.width * CGFloat(xRatio)
        let y = rect.maxY - rect.height * CGFloat(yRatio)
        return CGPoint(x: x, y: y)
    }

    func unproject(point: CGPoint, in rect: CGRect) -> Point {
        let xRatio = Double((point.x - rect.minX) / rect.width)
        let yRatio = Double((rect.maxY - point.y) / rect.height)

        let lng = minLng + xRatio * (maxLng - minLng)
        let lat = minLat + yRatio * (maxLat - minLat)
        return Point(lat: lat, lng: lng)
    }

    var cacheKey: String {
        let minLatKey = (minLat * 1000).rounded() / 1000
        let maxLatKey = (maxLat * 1000).rounded() / 1000
        let minLngKey = (minLng * 1000).rounded() / 1000
        let maxLngKey = (maxLng * 1000).rounded() / 1000
        return "\(minLatKey)|\(maxLatKey)|\(minLngKey)|\(maxLngKey)"
    }
}
