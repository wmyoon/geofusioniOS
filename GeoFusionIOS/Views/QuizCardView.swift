import SwiftUI

struct QuizCardView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if viewModel.currentRound == nil {
                introState
            } else if viewModel.isRoundActive, let question = viewModel.currentQuestion {
                questionState(question)
            } else {
                summaryState
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 3)
        )
    }

    private var introState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ready to start a round?")
                .font(.headline)
            Text("\(viewModel.selectedScope.title) uses \(viewModel.dimensionOrderForScope.count) questions per round.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button {
                viewModel.startRound()
            } label: {
                Label("Start Quiz", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityLabel("Start quiz round")
        }
    }

    @ViewBuilder
    private func questionState(_ question: QuizQuestion) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(question.dimension.displayName)
                    .font(.headline)
                Spacer()
                Text("Q \(viewModel.questionIndex + 1)/\(viewModel.currentRound?.questions.count ?? 0)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(prompt(for: question))
                .font(.subheadline)

            contentView(for: question)

            if let hint = viewModel.activeQuestionState.hintText {
                Text(hint)
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }

            if let error = viewModel.activeQuestionState.validationError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            if let result = viewModel.activeQuestionState.result {
                FeedbackBlock(result: result)
            }

            HStack {
                if !viewModel.activeQuestionState.isSubmitted {
                    Button {
                        viewModel.requestHint()
                    } label: {
                        Label("Hint", systemImage: "lightbulb")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Show hint")

                    Button {
                        viewModel.submitCurrentAnswer()
                    } label: {
                        Label("Submit", systemImage: "checkmark.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityLabel("Submit answer")
                } else {
                    Button {
                        viewModel.moveToNextQuestion()
                    } label: {
                        Text((viewModel.questionIndex + 1) == (viewModel.currentRound?.questions.count ?? 0) ? "Finish Round" : "Next Question")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityLabel("Continue")
                }
            }
        }
    }

    private var summaryState: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Round Summary")
                .font(.headline)
            Text("Total score: \(viewModel.roundScore)")
                .font(.title3.weight(.semibold))

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(viewModel.answered.enumerated()), id: \.offset) { _, item in
                        HStack {
                            Text(item.question.dimension.displayName)
                            Spacer()
                            Text("\(item.result.finalScore)")
                                .fontWeight(.semibold)
                        }
                        .font(.subheadline)
                    }
                }
            }
            .frame(maxHeight: 180)

            HStack {
                Button("Back to Intro") {
                    viewModel.clearRound()
                }
                .buttonStyle(.bordered)

                Button("Play Again") {
                    viewModel.restartRound()
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder
    private func contentView(for question: QuizQuestion) -> some View {
        switch question.dimension {
        case .outline:
            VStack(alignment: .leading, spacing: 10) {
                OutlineSilhouetteView(geometry: question.unit.geometry, cacheKey: question.unit.id)
                TextField("Type country/province name", text: textAnswerBinding)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .accessibilityLabel("Name answer")
            }

        case .location:
            GeoMapCanvasView(
                scope: viewModel.selectedScope,
                units: viewModel.currentUnits,
                targetUnit: question.unit,
                showTarget: viewModel.activeQuestionState.isSubmitted,
                readOnly: viewModel.activeQuestionState.isSubmitted,
                showLabels: false,
                guessedPoint: guessedPointBinding
            )
            .frame(height: 260)
            .accessibilityLabel("Tap map to answer location")

        case .capital:
            VStack(alignment: .leading, spacing: 10) {
                OutlineSilhouetteView(geometry: question.unit.geometry, cacheKey: question.unit.id)
                TextField("Type capital city", text: textAnswerBinding)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .accessibilityLabel("Capital answer")
            }

        case .population:
            VStack(alignment: .leading, spacing: 10) {
                OutlineSilhouetteView(geometry: question.unit.geometry, cacheKey: question.unit.id)
                TextField("Enter population (e.g. 84m)", text: textAnswerBinding)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.decimalPad)
                    .accessibilityLabel("Population answer")
            }

        case .area:
            VStack(alignment: .leading, spacing: 10) {
                OutlineSilhouetteView(geometry: question.unit.geometry, cacheKey: question.unit.id)
                TextField("Enter area km² (e.g. 125000)", text: textAnswerBinding)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.decimalPad)
                    .accessibilityLabel("Area answer")
            }

        case .chineseName:
            VStack(alignment: .leading, spacing: 10) {
                OutlineSilhouetteView(geometry: question.unit.geometry, cacheKey: question.unit.id)
                StretchChineseText(text: question.unit.nameLocal ?? question.unit.name)
                    .padding(.vertical, 4)

                ForEach(question.chineseNameOptions) { option in
                    Button {
                        selectedOptionBinding.wrappedValue = option
                    } label: {
                        HStack {
                            Image(systemName: selectedOptionBinding.wrappedValue?.id == option.id ? "largecircle.fill.circle" : "circle")
                            Text(option.label)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.secondary.opacity(0.4), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Option \(option.label)")
                }
            }
        }
    }

    private func prompt(for question: QuizQuestion) -> String {
        switch question.dimension {
        case .outline:
            return "Identify this region from its outline."
        case .location:
            return "Tap where \(question.unit.name) is located."
        case .capital:
            return "What is the capital of \(question.unit.name)?"
        case .population:
            return "Estimate the population of \(question.unit.name)."
        case .area:
            return "Estimate the area of \(question.unit.name) in km²."
        case .chineseName:
            return "Choose the matching English division name."
        }
    }

    private var textAnswerBinding: Binding<String> {
        Binding(
            get: { viewModel.activeQuestionState.textAnswer },
            set: { viewModel.activeQuestionState.textAnswer = $0 }
        )
    }

    private var guessedPointBinding: Binding<Point?> {
        Binding(
            get: { viewModel.activeQuestionState.guessedPoint },
            set: { viewModel.activeQuestionState.guessedPoint = $0 }
        )
    }

    private var selectedOptionBinding: Binding<ChineseNameOption?> {
        Binding(
            get: { viewModel.activeQuestionState.selectedOption },
            set: { viewModel.activeQuestionState.selectedOption = $0 }
        )
    }
}

private struct StretchChineseText: View {
    let text: String

    var body: some View {
        let chars = Array(text)
        HStack {
            ForEach(chars.indices, id: \.self) { index in
                Text(String(chars[index]))
                    .font(.title2.weight(.bold))
                if index < chars.count - 1 {
                    Spacer(minLength: 0)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
        .accessibilityLabel("Chinese name: \(text)")
    }
}

private struct FeedbackBlock: View {
    let result: QuestionResult

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Score \(result.finalScore)")
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(result.isCorrect ? Color.green.opacity(0.2) : Color.orange.opacity(0.2), in: Capsule())
                Spacer()
                if result.hintUsed {
                    Text("Hint penalty -15")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Text(result.feedback)
                .font(.subheadline)
            Text("Your answer: \(result.guessLabel)")
                .font(.footnote)
            Text("Correct answer: \(result.answerLabel)")
                .font(.footnote)
            if let detail = result.detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(.secondarySystemBackground))
        )
    }
}
