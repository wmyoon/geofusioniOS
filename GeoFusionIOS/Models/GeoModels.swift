import Foundation

enum GeoScope: String, Codable, CaseIterable, Identifiable {
    case world
    case china

    var id: String { rawValue }

    var title: String {
        switch self {
        case .world: return "World Countries"
        case .china: return "China Provinces"
        }
    }
}

enum QuizDimension: String, Codable, CaseIterable, Identifiable {
    case outline
    case location
    case capital
    case population
    case area
    case chineseName

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .outline: return "Outline"
        case .location: return "Location"
        case .capital: return "Capital"
        case .population: return "Population"
        case .area: return "Area"
        case .chineseName: return "Chinese Name"
        }
    }
}

struct Point: Codable, Hashable {
    let lat: Double
    let lng: Double
}

enum RegionGeometryType: String, Codable {
    case polygon = "Polygon"
    case multiPolygon = "MultiPolygon"
}

struct RegionGeometry: Codable, Hashable {
    let type: RegionGeometryType
    // [polygon][ring][point]
    let coordinates: [[[Point]]]
}

struct TimedMetric: Codable, Hashable {
    let value: Double
    let refDate: String
    let source: String?
}

struct GeoUnitRecord: Codable, Hashable, Identifiable {
    let id: String
    let code: String
    let name: String
    let nameLocal: String?
    let aliases: [String]
    let kind: String
    let regionHint: String
    let capitalPrimary: String
    let capitalAliases: [String]
    let centroid: Point
    let labelPoint: Point?
    let population: TimedMetric
    let areaKm2: TimedMetric
    let geometry: RegionGeometry

    var allNameAliases: [String] {
        [name] + aliases + (nameLocal.map { [$0] } ?? [])
    }

    var allCapitalAliases: [String] {
        [capitalPrimary] + capitalAliases
    }
}

struct GeoRegistryBundle: Codable {
    let scope: GeoScope
    let title: String
    let version: String
    let generatedAt: String
    let boundaryModel: String
    let dataNote: String
    let referenceLabel: String
    let source: String
    let units: [GeoUnitRecord]
}

struct QuestionResult: Codable, Hashable {
    let dimension: QuizDimension
    let rawScore: Int
    let finalScore: Int
    let hintUsed: Bool
    let isCorrect: Bool
    let guessLabel: String
    let answerLabel: String
    let feedback: String
    let detail: String?
}

struct DimensionProgress: Codable, Hashable {
    var attempts: Int
    var totalScore: Int
    var bestScore: Int

    static let empty = DimensionProgress(attempts: 0, totalScore: 0, bestScore: 0)
}

struct UnitProgress: Codable, Hashable {
    var rounds: Int
    var totalScore: Int
    var bestScore: Int
    var lastScore: Int
    var lastPlayedAt: Date?

    static let empty = UnitProgress(rounds: 0, totalScore: 0, bestScore: 0, lastScore: 0, lastPlayedAt: nil)
}

struct ProgressState: Codable, Hashable {
    var roundsPlayed: Int
    var totalQuestions: Int
    var bestRoundScore: Int
    var perDimension: [QuizDimension: DimensionProgress]
    var perUnit: [String: UnitProgress]

    static let empty: ProgressState = {
        let base = Dictionary(uniqueKeysWithValues: QuizDimension.allCases.map { ($0, DimensionProgress.empty) })
        return ProgressState(roundsPlayed: 0, totalQuestions: 0, bestRoundScore: 0, perDimension: base, perUnit: [:])
    }()

    enum CodingKeys: String, CodingKey {
        case roundsPlayed
        case totalQuestions
        case bestRoundScore
        case perDimension
        case perUnit
    }

    init(roundsPlayed: Int, totalQuestions: Int, bestRoundScore: Int, perDimension: [QuizDimension: DimensionProgress], perUnit: [String: UnitProgress]) {
        self.roundsPlayed = roundsPlayed
        self.totalQuestions = totalQuestions
        self.bestRoundScore = bestRoundScore
        self.perDimension = perDimension
        self.perUnit = perUnit

        for dimension in QuizDimension.allCases where self.perDimension[dimension] == nil {
            self.perDimension[dimension] = .empty
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        roundsPlayed = try container.decode(Int.self, forKey: .roundsPlayed)
        totalQuestions = try container.decode(Int.self, forKey: .totalQuestions)
        bestRoundScore = try container.decode(Int.self, forKey: .bestRoundScore)
        let rawPerDimension = try container.decode([String: DimensionProgress].self, forKey: .perDimension)
        perDimension = Dictionary(uniqueKeysWithValues: QuizDimension.allCases.map { ($0, rawPerDimension[$0.rawValue] ?? .empty) })
        perUnit = try container.decode([String: UnitProgress].self, forKey: .perUnit)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(roundsPlayed, forKey: .roundsPlayed)
        try container.encode(totalQuestions, forKey: .totalQuestions)
        try container.encode(bestRoundScore, forKey: .bestRoundScore)
        let rawPerDimension = Dictionary(uniqueKeysWithValues: perDimension.map { ($0.key.rawValue, $0.value) })
        try container.encode(rawPerDimension, forKey: .perDimension)
        try container.encode(perUnit, forKey: .perUnit)
    }
}
