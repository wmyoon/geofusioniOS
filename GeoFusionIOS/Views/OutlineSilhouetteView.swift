import SwiftUI

struct OutlineSilhouetteView: View {
    let geometry: RegionGeometry
    let cacheKey: String
    var fillColor: Color = .accentColor

    var body: some View {
        GeometryReader { proxy in
            let rect = proxy.frame(in: .local)
            let path = cachedPath(in: rect)

            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.secondarySystemBackground))
                path
                    .fill(fillColor.opacity(0.85))
                path
                    .stroke(Color.primary.opacity(0.5), lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .accessibilityLabel("Region silhouette")
        }
        .frame(height: 160)
    }

    private func cachedPath(in rect: CGRect) -> Path {
        let sizeKey = "\(Int(rect.width.rounded()))x\(Int(rect.height.rounded()))"
        let key = "silhouette|\(cacheKey)|\(sizeKey)"
        let cgPath = GeometryPathCache.shared.cgPath(forKey: key) {
            buildPathUncached(in: rect).cgPath
        }
        return Path(cgPath)
    }

    private func buildPathUncached(in rect: CGRect) -> Path {
        guard let polygon = GeometryMath.largestPolygon(geometry),
              let ring = polygon.first,
              ring.count >= 3 else {
            return Path()
        }

        let unwrapped = normalizedRingForDisplay(ring)
        let lngValues = unwrapped.map(\.lng)
        let latValues = unwrapped.map(\.lat)

        guard let minLng = lngValues.min(), let maxLng = lngValues.max(),
              let minLat = latValues.min(), let maxLat = latValues.max() else {
            return Path()
        }

        let width = max(maxLng - minLng, 1e-6)
        let height = max(maxLat - minLat, 1e-6)

        let padding: CGFloat = 12
        let drawable = rect.insetBy(dx: padding, dy: padding)
        let scale = min(drawable.width / width, drawable.height / height)

        let usedWidth = width * scale
        let usedHeight = height * scale
        let offsetX = drawable.minX + (drawable.width - usedWidth) / 2
        let offsetY = drawable.minY + (drawable.height - usedHeight) / 2

        var path = Path()
        for (index, point) in unwrapped.enumerated() {
            let x = offsetX + (point.lng - minLng) * scale
            let y = offsetY + (maxLat - point.lat) * scale
            if index == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }

        path.closeSubpath()
        return path
    }

    private func normalizedRingForDisplay(_ ring: [Point]) -> [Point] {
        guard !ring.isEmpty else { return [] }

        // O(n log n): choose the unwrapping reference by removing the largest gap on a wrapped circle.
        let reference = bestLongitudeReference(for: ring)
        let best = ring.map { point in
            Point(lat: point.lat, lng: adjustedLongitude(point.lng, reference: reference))
        }

        // Keep continuity ring-by-ring after choosing the best span.
        var output: [Point] = [best[0]]
        var previousLng = best[0].lng
        for point in best.dropFirst() {
            var lon = point.lng
            while lon - previousLng > 180 { lon -= 360 }
            while lon - previousLng < -180 { lon += 360 }
            output.append(Point(lat: point.lat, lng: lon))
            previousLng = lon
        }
        return output
    }

    private func bestLongitudeReference(for ring: [Point]) -> Double {
        let values = ring.map { normalize360($0.lng) }.sorted()
        guard !values.isEmpty else { return 0 }

        var largestGap = -Double.greatestFiniteMagnitude
        var gapEnd = values[0]

        for idx in values.indices {
            let current = values[idx]
            let next = idx == values.count - 1 ? values[0] + 360 : values[idx + 1]
            let gap = next - current
            if gap > largestGap {
                largestGap = gap
                gapEnd = next
            }
        }

        let ref360 = normalize360(gapEnd)
        return ref360 > 180 ? ref360 - 360 : ref360
    }

    private func adjustedLongitude(_ lon: Double, reference: Double) -> Double {
        var adjusted = lon
        while adjusted - reference > 180 { adjusted -= 360 }
        while adjusted - reference < -180 { adjusted += 360 }
        return adjusted
    }

    private func normalize360(_ value: Double) -> Double {
        let mod = value.truncatingRemainder(dividingBy: 360)
        return mod < 0 ? mod + 360 : mod
    }
}
