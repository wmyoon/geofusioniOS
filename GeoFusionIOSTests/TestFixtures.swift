import Foundation
@testable import GeoFusionIOS

enum TestFixtures {
    static func squareGeometry(minLat: Double = 0, maxLat: Double = 10, minLng: Double = 0, maxLng: Double = 10) -> RegionGeometry {
        RegionGeometry(
            type: .polygon,
            coordinates: [[[
                Point(lat: minLat, lng: minLng),
                Point(lat: minLat, lng: maxLng),
                Point(lat: maxLat, lng: maxLng),
                Point(lat: maxLat, lng: minLng),
                Point(lat: minLat, lng: minLng)
            ]]]
        )
    }

    static func makeUnit(
        id: String,
        code: String? = nil,
        name: String,
        nameLocal: String? = nil,
        aliases: [String] = [],
        regionHint: String = "Test Region",
        capital: String,
        capitalAliases: [String] = [],
        population: Double = 1_000_000,
        area: Double = 10_000,
        geometry: RegionGeometry = TestFixtures.squareGeometry()
    ) -> GeoUnitRecord {
        GeoUnitRecord(
            id: id,
            code: code ?? id,
            name: name,
            nameLocal: nameLocal,
            aliases: aliases,
            kind: "Test",
            regionHint: regionHint,
            capitalPrimary: capital,
            capitalAliases: capitalAliases,
            centroid: Point(lat: 5, lng: 5),
            labelPoint: nil,
            population: TimedMetric(value: population, refDate: "2024", source: nil),
            areaKm2: TimedMetric(value: area, refDate: "2024", source: nil),
            geometry: geometry
        )
    }

    static var palau: GeoUnitRecord {
        makeUnit(
            id: "PLW",
            name: "Palau",
            aliases: ["Republic of Palau"],
            capital: "Ngerulmud",
            capitalAliases: ["Koror"],
            population: 18_024,
            area: 459
        )
    }

    static var guangdong: GeoUnitRecord {
        makeUnit(
            id: "CN-GD",
            code: "CN-GD",
            name: "Guangdong",
            nameLocal: "广东省",
            aliases: ["Kwangtung"],
            regionHint: "South China",
            capital: "Guangzhou",
            capitalAliases: ["Canton"],
            population: 126_000_000,
            area: 179_800
        )
    }

    static func chineseUnits(count: Int = 6) -> [GeoUnitRecord] {
        (0..<count).map { index in
            makeUnit(
                id: "CN-\(index)",
                code: "CN-\(index)",
                name: "Province \(index)",
                nameLocal: "省\(index)",
                capital: "Capital \(index)",
                population: Double(1_000_000 + index * 10_000),
                area: Double(20_000 + index * 100)
            )
        }
    }
}
