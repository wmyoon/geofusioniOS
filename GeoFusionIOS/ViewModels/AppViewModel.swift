import Foundation
import SwiftUI

enum ChinaPanelSelection: String, CaseIterable, Identifiable {
    case map
    case capitals
    case stats

    var id: String { rawValue }

    var title: String {
        switch self {
        case .map: return "Map"
        case .capitals: return "Capitals"
        case .stats: return "Stats"
        }
    }

    var icon: String {
        switch self {
        case .map: return "map"
        case .capitals: return "building.columns"
        case .stats: return "chart.bar"
        }
    }
}

@MainActor
final class AppViewModel: ObservableObject {
    @Published var selectedScope: GeoScope = .world {
        didSet {
            if oldValue != selectedScope {
                resetRoundState()
            }
        }
    }
    @Published var selectedPanel: ChinaPanelSelection = .map
    @Published private(set) var registries: [GeoScope: GeoRegistryBundle] = [:]
    @Published private(set) var progress: ProgressState = .empty
    @Published private(set) var isLoading = true
    @Published var loadError: String?

    @Published private(set) var currentRound: QuizRound?
    @Published private(set) var questionIndex: Int = 0
    @Published var activeQuestionState = ActiveQuestionState()
    @Published private(set) var answered: [(question: QuizQuestion, result: QuestionResult)] = []

    private var roundCountByScope: [GeoScope: Int] = [.world: 0, .china: 0]
    private var previousRoundLastUnitByScope: [GeoScope: String] = [:]

    private let loader: RegistryLoader
    private let progressStore: ProgressStore
    private let engine: QuizEngine
    private let minimumSplashDuration: TimeInterval = 2.0

    init(loader: RegistryLoader = RegistryLoader(), progressStore: ProgressStore = ProgressStore(), engine: QuizEngine = QuizEngine()) {
        self.loader = loader
        self.progressStore = progressStore
        self.engine = engine
        self.progress = progressStore.load()

        Task {
            await loadRegistries()
        }
    }

    var currentRegistry: GeoRegistryBundle? {
        registries[selectedScope]
    }

    var currentUnits: [GeoUnitRecord] {
        currentRegistry?.units ?? []
    }

    var currentQuestion: QuizQuestion? {
        guard let currentRound,
              questionIndex >= 0,
              questionIndex < currentRound.questions.count else {
            return nil
        }
        return currentRound.questions[questionIndex]
    }

    var isRoundActive: Bool {
        currentRound != nil && questionIndex < (currentRound?.questions.count ?? 0)
    }

    var isSummaryVisible: Bool {
        currentRound != nil && questionIndex >= (currentRound?.questions.count ?? 0)
    }

    var roundScore: Int {
        answered.reduce(0) { $0 + $1.result.finalScore }
    }

    var strongestDimension: QuizDimension? {
        progress.perDimension
            .filter { $0.value.attempts > 0 }
            .max { lhs, rhs in
                let lhsAverage = Double(lhs.value.totalScore) / Double(max(lhs.value.attempts, 1))
                let rhsAverage = Double(rhs.value.totalScore) / Double(max(rhs.value.attempts, 1))
                return lhsAverage < rhsAverage
            }?
            .key
    }

    var dimensionOrderForScope: [QuizDimension] {
        engine.dimensions(for: selectedScope, units: currentUnits)
    }

    func startRound() {
        guard let registry = registries[selectedScope], !registry.units.isEmpty else { return }
        let roundCount = roundCountByScope[selectedScope] ?? 0
        let previousLastUnit = previousRoundLastUnitByScope[selectedScope]
        let round = engine.buildRound(
            scope: selectedScope,
            units: registry.units,
            roundCount: roundCount,
            previousRoundLastUnitID: previousLastUnit
        )

        currentRound = round
        questionIndex = 0
        answered = []
        activeQuestionState = ActiveQuestionState()
        roundCountByScope[selectedScope] = roundCount + 1
    }

    func requestHint() {
        guard let question = currentQuestion,
              !activeQuestionState.isSubmitted else {
            return
        }
        activeQuestionState.hintUsed = true
        activeQuestionState.hintText = QuizScorer.hint(for: question)
    }

    func submitCurrentAnswer() {
        guard let question = currentQuestion else { return }
        guard !activeQuestionState.isSubmitted else { return }

        switch question.dimension {
        case .outline, .capital:
            if activeQuestionState.textAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                activeQuestionState.validationError = "Enter a name before submitting."
                return
            }
        case .population, .area:
            let text = activeQuestionState.textAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty {
                activeQuestionState.validationError = "Enter a numeric value before submitting."
                return
            }
            if NumberParser.parseHumanNumber(text) == nil {
                activeQuestionState.validationError = "Use a valid number format, like 84m or 1.2b."
                return
            }
        case .location:
            if activeQuestionState.guessedPoint == nil {
                activeQuestionState.validationError = "Tap the map to place a pin."
                return
            }
        case .chineseName:
            if activeQuestionState.selectedOption == nil {
                activeQuestionState.validationError = "Select an option before submitting."
                return
            }
        }

        activeQuestionState.validationError = nil
        let result = QuizScorer.score(
            question: question,
            guessText: activeQuestionState.textAnswer,
            guessedPoint: activeQuestionState.guessedPoint,
            selectedOption: activeQuestionState.selectedOption,
            hintUsed: activeQuestionState.hintUsed
        )
        activeQuestionState.result = result
        answered.append((question, result))
    }

    func moveToNextQuestion() {
        guard currentRound != nil else { return }
        guard activeQuestionState.isSubmitted else { return }

        questionIndex += 1
        activeQuestionState = ActiveQuestionState()

        if isSummaryVisible {
            completeRound()
        }
    }

    func restartRound() {
        startRound()
    }

    func clearRound() {
        resetRoundState()
    }

    func reloadRegistries() {
        Task {
            await loadRegistries()
        }
    }

    func progressForDimension(_ dimension: QuizDimension) -> DimensionProgress {
        progress.perDimension[dimension] ?? .empty
    }

    func isMetricHidden(_ dimension: QuizDimension, metric: QuizDimension) -> Bool {
        dimension == metric
    }

    private func loadRegistries() async {
        let startTime = Date()
        isLoading = true
        loadError = nil

        do {
            let bundles = try loader.loadAll()
            registries = bundles
        } catch {
            loadError = "Failed to load registries: \(error.localizedDescription)"
        }

        let elapsed = Date().timeIntervalSince(startTime)
        if elapsed < minimumSplashDuration {
            let remaining = minimumSplashDuration - elapsed
            let nanoseconds = UInt64((remaining * 1_000_000_000).rounded())
            try? await Task.sleep(nanoseconds: nanoseconds)
        }

        isLoading = false
    }

    private func completeRound() {
        guard let currentRound else { return }

        if let last = currentRound.questions.last {
            previousRoundLastUnitByScope[selectedScope] = last.unit.id
        }

        progress = progressStore.applyRound(state: progress, questionResults: answered)
    }

    private func resetRoundState() {
        currentRound = nil
        questionIndex = 0
        answered = []
        activeQuestionState = ActiveQuestionState()
    }
}
