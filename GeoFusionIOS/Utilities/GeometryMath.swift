import CoreGraphics
import Foundation

enum GeometryMath {
    private static let earthRadiusKm = 6_371.0

    static func haversineDistanceKm(from a: Point, to b: Point) -> Double {
        let lat1 = a.lat * .pi / 180
        let lat2 = b.lat * .pi / 180
        let dLat = (b.lat - a.lat) * .pi / 180
        let dLon = (b.lng - a.lng) * .pi / 180

        let h = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        let c = 2 * atan2(sqrt(h), sqrt(max(0, 1 - h)))
        return earthRadiusKm * c
    }

    static func pointInGeometry(_ point: Point, geometry: RegionGeometry) -> Bool {
        geometry.coordinates.contains { polygon in
            pointInPolygon(point, polygon: polygon)
        }
    }

    static func distanceToGeometryKm(point: Point, geometry: RegionGeometry) -> Double {
        if pointInGeometry(point, geometry: geometry) {
            return 0
        }

        var minDistance = Double.greatestFiniteMagnitude
        let latRef = point.lat * .pi / 180
        let px = 0.0
        let py = 0.0

        for polygon in geometry.coordinates {
            for ring in polygon where ring.count >= 2 {
                let unwrapped = unwrapRing(ring, around: point.lng)
                for idx in 0..<(unwrapped.count - 1) {
                    let a = unwrapped[idx]
                    let b = unwrapped[idx + 1]
                    let ax = localX(lng: a.lng, centerLng: point.lng, latRef: latRef)
                    let ay = localY(lat: a.lat, centerLat: point.lat)
                    let bx = localX(lng: b.lng, centerLng: point.lng, latRef: latRef)
                    let by = localY(lat: b.lat, centerLat: point.lat)
                    let dist = pointToSegmentDistance(px: px, py: py, ax: ax, ay: ay, bx: bx, by: by)
                    if dist < minDistance {
                        minDistance = dist
                    }
                }
            }
        }

        return minDistance.isFinite ? minDistance : 20_000
    }

    static func centroidDistanceKm(from point: Point, to centroid: Point) -> Double {
        haversineDistanceKm(from: point, to: centroid)
    }

    static func largestPolygon(_ geometry: RegionGeometry) -> [[Point]]? {
        geometry.coordinates.max { lhs, rhs in
            polygonAreaForComparison(lhs) < polygonAreaForComparison(rhs)
        }
    }

    static func bounds(for geometry: RegionGeometry) -> (minLat: Double, maxLat: Double, minLng: Double, maxLng: Double)? {
        var minLat = Double.greatestFiniteMagnitude
        var maxLat = -Double.greatestFiniteMagnitude
        var minLng = Double.greatestFiniteMagnitude
        var maxLng = -Double.greatestFiniteMagnitude

        var found = false
        for polygon in geometry.coordinates {
            for ring in polygon {
                for point in ring {
                    found = true
                    minLat = min(minLat, point.lat)
                    maxLat = max(maxLat, point.lat)
                    minLng = min(minLng, point.lng)
                    maxLng = max(maxLng, point.lng)
                }
            }
        }

        return found ? (minLat, maxLat, minLng, maxLng) : nil
    }

    private static func pointInPolygon(_ point: Point, polygon: [[Point]]) -> Bool {
        guard let outer = polygon.first else { return false }

        let outerRing = unwrapRing(outer, around: point.lng)
        let adjustedPoint = Point(lat: point.lat, lng: adjustedLongitude(point.lng, reference: point.lng))
        guard pointInRing(adjustedPoint, ring: outerRing) else { return false }

        for hole in polygon.dropFirst() {
            let holeRing = unwrapRing(hole, around: point.lng)
            if pointInRing(adjustedPoint, ring: holeRing) {
                return false
            }
        }

        return true
    }

    private static func pointInRing(_ point: Point, ring: [Point]) -> Bool {
        guard ring.count >= 3 else { return false }
        var inside = false

        var previous = ring.last!
        for current in ring {
            let xi = current.lng
            let yi = current.lat
            let xj = previous.lng
            let yj = previous.lat

            let intersects = ((yi > point.lat) != (yj > point.lat))
                && (point.lng < (xj - xi) * (point.lat - yi) / ((yj - yi) == 0 ? 1e-12 : (yj - yi)) + xi)
            if intersects {
                inside.toggle()
            }
            previous = current
        }

        return inside
    }

    private static func unwrapRing(_ ring: [Point], around targetLng: Double) -> [Point] {
        guard !ring.isEmpty else { return [] }
        var result: [Point] = []
        result.reserveCapacity(ring.count)

        var previousLng = adjustedLongitude(ring[0].lng, reference: targetLng)
        result.append(Point(lat: ring[0].lat, lng: previousLng))

        for point in ring.dropFirst() {
            var lon = point.lng
            while lon - previousLng > 180 { lon -= 360 }
            while lon - previousLng < -180 { lon += 360 }
            previousLng = lon
            result.append(Point(lat: point.lat, lng: lon))
        }

        return result
    }

    private static func adjustedLongitude(_ lon: Double, reference: Double) -> Double {
        var adjusted = lon
        while adjusted - reference > 180 { adjusted -= 360 }
        while adjusted - reference < -180 { adjusted += 360 }
        return adjusted
    }

    private static func localX(lng: Double, centerLng: Double, latRef: Double) -> Double {
        let dLon = (lng - centerLng) * .pi / 180
        return earthRadiusKm * dLon * cos(latRef)
    }

    private static func localY(lat: Double, centerLat: Double) -> Double {
        let dLat = (lat - centerLat) * .pi / 180
        return earthRadiusKm * dLat
    }

    private static func pointToSegmentDistance(px: Double, py: Double, ax: Double, ay: Double, bx: Double, by: Double) -> Double {
        let abx = bx - ax
        let aby = by - ay
        let apx = px - ax
        let apy = py - ay

        let ab2 = abx * abx + aby * aby
        if ab2 == 0 {
            return hypot(apx, apy)
        }

        let t = max(0, min(1, (apx * abx + apy * aby) / ab2))
        let cx = ax + t * abx
        let cy = ay + t * aby
        return hypot(px - cx, py - cy)
    }

    private static func polygonSignedArea(_ ring: [Point]) -> Double {
        guard ring.count > 2 else { return 0 }
        var area = 0.0
        for i in 0..<(ring.count - 1) {
            area += (ring[i].lng * ring[i + 1].lat) - (ring[i + 1].lng * ring[i].lat)
        }
        return area / 2
    }

    private static func polygonAreaForComparison(_ polygon: [[Point]]) -> Double {
        guard let outer = polygon.first, !outer.isEmpty else { return 0 }
        let unwrapped = unwrapRing(outer, around: outer[0].lng)
        return abs(polygonSignedArea(unwrapped))
    }
}

private final class CachedCGPathBox: NSObject {
    let path: CGPath

    init(path: CGPath) {
        self.path = path
    }
}

final class GeometryPathCache {
    static let shared = GeometryPathCache()

    private let cache = NSCache<NSString, CachedCGPathBox>()

    private init() {
        // Enough headroom for per-unit silhouettes plus map variants.
        cache.countLimit = 768
    }

    func cgPath(forKey key: String, build: () -> CGPath) -> CGPath {
        let nsKey = key as NSString
        if let cached = cache.object(forKey: nsKey) {
            return cached.path
        }

        let path = build()
        cache.setObject(CachedCGPathBox(path: path), forKey: nsKey)
        return path
    }

    func clear() {
        cache.removeAllObjects()
    }
}
