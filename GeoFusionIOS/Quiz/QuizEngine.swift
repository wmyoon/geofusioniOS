import Foundation

struct QuizEngine {
    private let baseSeed: Int

    init(baseSeed: Int = Int(Date().timeIntervalSince1970 * 1000).quotientAndRemainder(dividingBy: 2_147_483_647).remainder) {
        self.baseSeed = baseSeed
    }

    func dimensions(for scope: GeoScope, units: [GeoUnitRecord]) -> [QuizDimension] {
        switch scope {
        case .world:
            return [.outline, .location, .capital, .population, .area]
        case .china:
            let hasLocalNames = units.contains { !($0.nameLocal?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) }
            var dimensions: [QuizDimension] = [.outline, .location, .capital, .population, .area]
            if hasLocalNames {
                dimensions.append(.chineseName)
            }
            return dimensions
        }
    }

    func buildRound(
        scope: GeoScope,
        units: [GeoUnitRecord],
        roundCount: Int,
        previousRoundLastUnitID: String?
    ) -> QuizRound {
        let availableDimensions = dimensions(for: scope, units: units)
        let roundSeed = baseSeed + (roundCount * 7919) + 17

        var dimensionRNG = Mulberry32(seed: roundSeed + 71)
        var shuffledDimensions = availableDimensions
        dimensionRNG.shuffle(&shuffledDimensions)

        var rng = Mulberry32(seed: roundSeed)
        var questions: [QuizQuestion] = []
        var previousUnitID: String?

        for (index, dimension) in shuffledDimensions.enumerated() {
            let pool: [GeoUnitRecord]
            if dimension == .chineseName {
                pool = units.filter { !($0.nameLocal?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) }
            } else {
                pool = units
            }

            guard !pool.isEmpty else { continue }

            let selectedUnit = pickUnit(
                pool: pool,
                rng: &rng,
                previousQuestionUnitID: previousUnitID,
                previousRoundLastUnitID: index == 0 ? previousRoundLastUnitID : nil
            )

            let chineseOptions: [ChineseNameOption]
            if dimension == .chineseName {
                chineseOptions = makeChineseOptions(correctUnit: selectedUnit, pool: pool, rng: &rng)
            } else {
                chineseOptions = []
            }

            let question = QuizQuestion(dimension: dimension, unit: selectedUnit, chineseNameOptions: chineseOptions)
            questions.append(question)
            previousUnitID = selectedUnit.id
        }

        return QuizRound(scope: scope, seed: roundSeed, questions: questions)
    }

    private func pickUnit(
        pool: [GeoUnitRecord],
        rng: inout Mulberry32,
        previousQuestionUnitID: String?,
        previousRoundLastUnitID: String?
    ) -> GeoUnitRecord {
        let bestCandidate = pool[rng.nextInt(upperBound: pool.count)]

        for _ in 0..<50 {
            let candidate = pool[rng.nextInt(upperBound: pool.count)]
            if let previousQuestionUnitID, candidate.id == previousQuestionUnitID { continue }
            if let previousRoundLastUnitID, candidate.id == previousRoundLastUnitID { continue }
            return candidate
        }

        if let previousQuestionUnitID {
            if let fallback = pool.first(where: { $0.id != previousQuestionUnitID && $0.id != previousRoundLastUnitID }) {
                return fallback
            }
            if let fallback = pool.first(where: { $0.id != previousQuestionUnitID }) {
                return fallback
            }
        }

        if let previousRoundLastUnitID,
           let fallback = pool.first(where: { $0.id != previousRoundLastUnitID }) {
            return fallback
        }

        return bestCandidate
    }

    private func makeChineseOptions(correctUnit: GeoUnitRecord, pool: [GeoUnitRecord], rng: inout Mulberry32) -> [ChineseNameOption] {
        var distractors = pool.filter { $0.id != correctUnit.id }
        rng.shuffle(&distractors)

        let picked = Array(distractors.prefix(3))
        var options: [ChineseNameOption] = [
            ChineseNameOption(label: correctUnit.name, isCorrect: true)
        ] + picked.map { ChineseNameOption(label: $0.name, isCorrect: false) }

        // Enforce exactly 4 options when possible.
        if options.count < 4 {
            for unit in pool where options.count < 4 {
                if options.contains(where: { $0.label == unit.name }) { continue }
                options.append(ChineseNameOption(label: unit.name, isCorrect: unit.id == correctUnit.id))
            }
        }

        options = Array(options.prefix(4))
        while options.count < 4 {
            options.append(ChineseNameOption(label: "", isCorrect: false))
        }

        rng.shuffle(&options)
        return options
    }
}
