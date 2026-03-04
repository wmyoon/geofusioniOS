import Foundation

final class RegistryLoader {
    enum LoaderError: Error {
        case bundleResourceMissing(String)
        case decodingFailed(String)
        case emptyRegistry
    }

    private let bundle: Bundle
    private let decoder: JSONDecoder

    init(bundle: Bundle = .main) {
        self.bundle = bundle
        self.decoder = JSONDecoder()
    }

    func loadRegistry(scope: GeoScope) throws -> GeoRegistryBundle {
        switch scope {
        case .world:
            return try loadWorldRegistry()
        case .china:
            return try loadChinaRegistry()
        }
    }

    func loadAll() throws -> [GeoScope: GeoRegistryBundle] {
        let world = try loadRegistry(scope: .world)
        let china = try loadRegistry(scope: .china)
        return [.world: world, .china: china]
    }

    private func loadWorldRegistry() throws -> GeoRegistryBundle {
        do {
            let data = try loadRegistryData(primaryOverride: AppConfig.worldRegistryOverride, primaryBundlePath: AppConfig.worldRegistryBundlePath)
            let raw = try decoder.decode(WorldRawRegistry.self, from: data)
            let units = raw.countries.compactMap(normalizeWorldCountry(_:)).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            guard !units.isEmpty else { throw LoaderError.emptyRegistry }

            return GeoRegistryBundle(
                scope: .world,
                title: "World Countries",
                version: raw.version,
                generatedAt: raw.generatedAt,
                boundaryModel: raw.boundaryModel,
                dataNote: raw.dataNote,
                referenceLabel: "Population and area years from world registry entries",
                source: raw.source,
                units: units
            )
        } catch {
            let fallbackData = try loadBundleJSON(path: AppConfig.worldFallbackBundlePath)
            let raw = try decoder.decode(WorldRawRegistry.self, from: fallbackData)
            let units = raw.countries.compactMap(normalizeWorldCountry(_:)).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            guard !units.isEmpty else { throw LoaderError.emptyRegistry }
            return GeoRegistryBundle(
                scope: .world,
                title: "World Countries",
                version: raw.version,
                generatedAt: raw.generatedAt,
                boundaryModel: raw.boundaryModel,
                dataNote: raw.dataNote,
                referenceLabel: "Population and area years from world registry entries",
                source: raw.source,
                units: units
            )
        }
    }

    private func loadChinaRegistry() throws -> GeoRegistryBundle {
        do {
            let data = try loadRegistryData(primaryOverride: AppConfig.chinaRegistryOverride, primaryBundlePath: AppConfig.chinaRegistryBundlePath)
            let raw = try decoder.decode(ChinaRawRegistry.self, from: data)
            let units = raw.divisions.compactMap(normalizeChinaDivision(_:)).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            guard !units.isEmpty else { throw LoaderError.emptyRegistry }

            return GeoRegistryBundle(
                scope: .china,
                title: "China Provinces (PRC ADM1)",
                version: raw.version,
                generatedAt: raw.generatedAt,
                boundaryModel: raw.boundaryModel,
                dataNote: raw.dataNote,
                referenceLabel: raw.referenceYear.map { "Reference year: \($0)" } ?? "Reference year unavailable",
                source: raw.source,
                units: units
            )
        } catch {
            let fallbackData = try loadBundleJSON(path: AppConfig.chinaFallbackBundlePath)
            let raw = try decoder.decode(ChinaRawRegistry.self, from: fallbackData)
            let units = raw.divisions.compactMap(normalizeChinaDivision(_:)).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            guard !units.isEmpty else { throw LoaderError.emptyRegistry }

            return GeoRegistryBundle(
                scope: .china,
                title: "China Provinces (PRC ADM1)",
                version: raw.version,
                generatedAt: raw.generatedAt,
                boundaryModel: raw.boundaryModel,
                dataNote: raw.dataNote,
                referenceLabel: raw.referenceYear.map { "Reference year: \($0)" } ?? "Reference year unavailable",
                source: raw.source,
                units: units
            )
        }
    }

    private func loadRegistryData(primaryOverride: String?, primaryBundlePath: String) throws -> Data {
        if let primaryOverride, !primaryOverride.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let data = try? loadOverride(pathOrURL: primaryOverride) {
            return data
        }
        return try loadBundleJSON(path: primaryBundlePath)
    }

    private func loadOverride(pathOrURL: String) throws -> Data {
        if let url = URL(string: pathOrURL), url.scheme?.lowercased().hasPrefix("http") == true {
            return try Data(contentsOf: url)
        }

        let fileURL: URL
        if pathOrURL.hasPrefix("/") {
            fileURL = URL(fileURLWithPath: pathOrURL)
        } else {
            fileURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appending(path: pathOrURL)
        }
        return try Data(contentsOf: fileURL)
    }

    private func loadBundleJSON(path: String) throws -> Data {
        let components = path.split(separator: "/").map(String.init)
        guard let filename = components.last else {
            throw LoaderError.bundleResourceMissing(path)
        }
        let subdirectory = components.dropLast().joined(separator: "/")
        let resourceSubdirectory = subdirectory.isEmpty ? nil : subdirectory

        let url = bundle.url(forResource: filename, withExtension: "json", subdirectory: resourceSubdirectory)
            ?? bundle.url(forResource: filename, withExtension: "json")

        guard let url else {
            throw LoaderError.bundleResourceMissing(path)
        }

        return try Data(contentsOf: url)
    }

    private func normalizeWorldCountry(_ raw: WorldRawCountry) -> GeoUnitRecord? {
        let id = raw.iso3.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = raw.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let capital = raw.capital.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !id.isEmpty, !name.isEmpty, !capital.isEmpty else { return nil }
        guard let geometry = toRegionGeometry(raw.geometry) else { return nil }
        guard validCoordinate(raw.centroid.lat, raw.centroid.lng) else { return nil }
        guard raw.population.value.isFinite, raw.area.value.isFinite else { return nil }

        return GeoUnitRecord(
            id: id,
            code: id,
            name: name,
            nameLocal: nil,
            aliases: raw.aliases ?? [],
            kind: "Country",
            regionHint: raw.continent?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? raw.continent! : "Unknown",
            capitalPrimary: capital,
            capitalAliases: raw.capitalAliases ?? [],
            centroid: Point(lat: raw.centroid.lat, lng: raw.centroid.lng),
            labelPoint: nil,
            population: TimedMetric(value: raw.population.value, refDate: String(raw.population.year), source: nil),
            areaKm2: TimedMetric(value: raw.area.value, refDate: String(raw.area.year), source: nil),
            geometry: geometry
        )
    }

    private func normalizeChinaDivision(_ raw: ChinaRawDivision) -> GeoUnitRecord? {
        let id = raw.divisionId.trimmingCharacters(in: .whitespacesAndNewlines)
        let code = raw.isoCode?.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalCode = (code?.isEmpty == false ? code! : id)
        let name = raw.nameEn.trimmingCharacters(in: .whitespacesAndNewlines)
        let capital = raw.capitalPrimary.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !id.isEmpty, !name.isEmpty, !capital.isEmpty else { return nil }
        guard let geometry = toRegionGeometry(raw.geometry) else { return nil }
        guard validCoordinate(raw.centroid.lat, raw.centroid.lng) else { return nil }
        guard raw.population.value.isFinite, raw.areaKm2.value.isFinite else { return nil }

        let labelPoint: Point?
        if let lp = raw.labelPoint, validCoordinate(lp.lat, lp.lng) {
            labelPoint = Point(lat: lp.lat, lng: lp.lng)
        } else {
            labelPoint = nil
        }

        return GeoUnitRecord(
            id: id,
            code: finalCode,
            name: name,
            nameLocal: raw.nameZh,
            aliases: raw.aliases ?? [],
            kind: raw.type,
            regionHint: raw.regionHint,
            capitalPrimary: capital,
            capitalAliases: raw.capitalAliases ?? [],
            centroid: Point(lat: raw.centroid.lat, lng: raw.centroid.lng),
            labelPoint: labelPoint,
            population: TimedMetric(value: raw.population.value, refDate: raw.population.refDate, source: raw.population.source),
            areaKm2: TimedMetric(value: raw.areaKm2.value, refDate: raw.areaKm2.refDate, source: raw.areaKm2.source),
            geometry: geometry
        )
    }

    private func validCoordinate(_ lat: Double, _ lng: Double) -> Bool {
        lat.isFinite && lng.isFinite && lat >= -90 && lat <= 90
    }

    private func toRegionGeometry(_ raw: RawGeometry) -> RegionGeometry? {
        guard let type = raw.type else { return nil }
        switch type {
        case .polygon:
            guard let ringCollection = raw.polygonCoordinates else { return nil }
            let converted = convertRingCollection(ringCollection)
            guard !converted.isEmpty else { return nil }
            return RegionGeometry(type: .polygon, coordinates: [converted])
        case .multiPolygon:
            guard let multi = raw.multiPolygonCoordinates else { return nil }
            let converted = multi.map(convertRingCollection)
            guard converted.contains(where: { !$0.isEmpty }) else { return nil }
            return RegionGeometry(type: .multiPolygon, coordinates: converted)
        }
    }

    private func convertRingCollection(_ ringCollection: [[[Double]]]?) -> [[Point]] {
        guard let ringCollection else { return [] }
        return ringCollection.compactMap { ring in
            let points = ring.compactMap { pair -> Point? in
                guard pair.count >= 2,
                      pair[0].isFinite,
                      pair[1].isFinite else {
                    return nil
                }
                return Point(lat: pair[1], lng: pair[0])
            }
            if points.count >= 3 {
                if points.first != points.last {
                    return points + [points.first!]
                }
                return points
            }
            return nil
        }
    }
}

private struct WorldRawRegistry: Decodable {
    let version: String
    let generatedAt: String
    let boundaryModel: String
    let dataNote: String
    let source: String
    let countries: [WorldRawCountry]
}

private struct WorldRawCountry: Decodable {
    let iso3: String
    let name: String
    let aliases: [String]?
    let continent: String?
    let capital: String
    let capitalAliases: [String]?
    let centroid: RawPoint
    let population: YearMetric
    let area: YearMetric
    let geometry: RawGeometry
}

private struct YearMetric: Decodable {
    let value: Double
    let year: Int
}

private struct ChinaRawRegistry: Decodable {
    let version: String
    let generatedAt: String
    let boundaryModel: String
    let dataNote: String
    let referenceYear: String?
    let source: String
    let divisions: [ChinaRawDivision]
}

private struct ChinaRawDivision: Decodable {
    let divisionId: String
    let isoCode: String?
    let nameEn: String
    let nameZh: String?
    let type: String
    let regionHint: String
    let aliases: [String]?
    let capitalPrimary: String
    let capitalAliases: [String]?
    let centroid: RawPoint
    let labelPoint: RawPoint?
    let population: DatedMetric
    let areaKm2: DatedMetric
    let geometry: RawGeometry
}

private struct DatedMetric: Decodable {
    let value: Double
    let refDate: String
    let source: String?
}

private struct RawPoint: Decodable {
    let lat: Double
    let lng: Double

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self) {
            lat = try container.decode(Double.self, forKey: .lat)
            lng = try container.decode(Double.self, forKey: .lng)
            return
        }

        var array = try decoder.unkeyedContainer()
        let first = try array.decode(Double.self)
        let second = try array.decode(Double.self)
        lng = first
        lat = second
    }

    private enum CodingKeys: String, CodingKey {
        case lat
        case lng
    }
}

private struct RawGeometry: Decodable {
    let rawType: String
    let polygonCoordinates: [[[Double]]]?
    let multiPolygonCoordinates: [[[[Double]]]]?

    var type: RegionGeometryType? {
        RegionGeometryType(rawValue: rawType)
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case coordinates
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedType = try container.decode(String.self, forKey: .type)
        rawType = decodedType

        switch RegionGeometryType(rawValue: decodedType) {
        case .polygon:
            polygonCoordinates = try? container.decode([[[Double]]].self, forKey: .coordinates)
            multiPolygonCoordinates = nil
        case .multiPolygon:
            polygonCoordinates = nil
            multiPolygonCoordinates = try? container.decode([[[[Double]]]].self, forKey: .coordinates)
        case .none:
            polygonCoordinates = nil
            multiPolygonCoordinates = nil
        }
    }
}
