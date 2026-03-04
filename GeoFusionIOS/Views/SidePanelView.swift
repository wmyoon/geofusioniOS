import SwiftUI

struct SidePanelView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Progress")
                .font(.headline)

            ForEach(QuizDimension.allCases) { dimension in
                let stats = viewModel.progressForDimension(dimension)
                let average = stats.attempts == 0 ? 0 : Int((Double(stats.totalScore) / Double(stats.attempts)).rounded())

                HStack {
                    Text(dimension.displayName)
                        .font(.caption)
                    Spacer()
                    Text("\(average)")
                        .font(.caption.monospacedDigit())
                }

                ProgressView(value: stats.attempts == 0 ? 0 : Double(average), total: 100)
                    .tint(color(for: average))
            }

            Divider()

            HStack {
                Text("Strongest")
                    .font(.subheadline)
                Spacer()
                Text(viewModel.strongestDimension?.displayName ?? "N/A")
                    .font(.subheadline.weight(.semibold))
            }

            if let registry = viewModel.currentRegistry {
                Divider()
                Text("Data")
                    .font(.headline)
                Text("Boundary model: \(registry.boundaryModel)")
                    .font(.caption)
                Text("Units loaded: \(registry.units.count)")
                    .font(.caption)
                Text(registry.dataNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let question = viewModel.currentQuestion {
                Divider()
                Text("Current Unit")
                    .font(.headline)
                Text(question.unit.name)
                    .font(.subheadline.weight(.semibold))
                if let local = question.unit.nameLocal, !local.isEmpty {
                    Text(local)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text("Capital: \(question.unit.capitalPrimary)")
                    .font(.caption)

                if !viewModel.isMetricHidden(question.dimension, metric: .population) {
                    Text("Population: \(NumberParser.formatLargeNumber(question.unit.population.value))")
                        .font(.caption)
                    Text("Population ref: \(question.unit.population.refDate)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                if !viewModel.isMetricHidden(question.dimension, metric: .area) {
                    Text(String(format: "Area: %.0f km²", question.unit.areaKm2.value))
                        .font(.caption)
                    Text("Area ref: \(question.unit.areaKm2.refDate)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        )
    }

    private func color(for score: Int) -> Color {
        switch score {
        case 80...100: return .green
        case 60..<80: return .orange
        default: return .red
        }
    }
}
