import SwiftUI

struct ChinaPanelsView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var dummyGuess: Point? = nil

    var body: some View {
        Group {
            switch viewModel.selectedPanel {
            case .map:
                mapPanel
            case .capitals:
                capitalsPanel
            case .stats:
                statsPanel
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        )
    }

    private var chinaUnits: [GeoUnitRecord] {
        viewModel.registries[.china]?.units ?? []
    }

    private var mapPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("China Provincial Map")
                .font(.headline)

            GeoMapCanvasView(
                scope: .china,
                units: chinaUnits,
                targetUnit: nil,
                showTarget: false,
                readOnly: true,
                showLabels: false,
                guessedPoint: $dummyGuess
            )
            .frame(height: 320)
        }
    }

    private var capitalsPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Province Capitals")
                .font(.headline)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(chinaUnits) { unit in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(displayName(for: unit))
                                .font(.subheadline.weight(.semibold))
                            Text("Capital: \(unit.capitalPrimary)")
                                .font(.footnote)
                            if !unit.capitalAliases.isEmpty {
                                Text("Aliases: \(unit.capitalAliases.joined(separator: ", "))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 6)
                        Divider()
                    }
                }
            }
            .frame(maxHeight: 320)
        }
    }

    private var statsPanel: some View {
        ChinaStatsPanel(units: chinaUnits)
    }

    private func displayName(for unit: GeoUnitRecord) -> String {
        if let local = unit.nameLocal, !local.isEmpty {
            return "\(unit.name) (\(local))"
        }
        return unit.name
    }
}

private struct ChinaStatsPanel: View {
    enum SortMetric: String, CaseIterable, Identifiable {
        case area
        case population

        var id: String { rawValue }

        var title: String {
            switch self {
            case .area: return "Area"
            case .population: return "Population"
            }
        }
    }

    let units: [GeoUnitRecord]
    @State private var sortMetric: SortMetric = .area

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("China Stats")
                    .font(.headline)
                Spacer()
                Picker("Sort", selection: $sortMetric) {
                    ForEach(SortMetric.allCases) { metric in
                        Text(metric.title).tag(metric)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 220)
            }

            headerRow

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(sortedUnits.enumerated()), id: \.element.id) { index, unit in
                        HStack(alignment: .top) {
                            Text("\(index + 1)")
                                .frame(width: 36, alignment: .leading)
                                .font(.footnote.monospacedDigit())

                            Text(unit.nameLocal?.isEmpty == false ? "\(unit.name) (\(unit.nameLocal!))" : unit.name)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .font(.footnote)

                            Text(String(format: "%.0f", unit.areaKm2.value))
                                .frame(width: 92, alignment: .trailing)
                                .font(.footnote.monospacedDigit())

                            Text(NumberParser.formatLargeNumber(unit.population.value))
                                .frame(width: 92, alignment: .trailing)
                                .font(.footnote.monospacedDigit())
                        }
                        Divider()
                    }
                }
            }
            .frame(maxHeight: 300)

            Text(referenceSummary)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var headerRow: some View {
        HStack {
            Text("Rank").frame(width: 36, alignment: .leading)
            Text("Province/Division").frame(maxWidth: .infinity, alignment: .leading)
            Text("Area (km²)").frame(width: 92, alignment: .trailing)
            Text("Population").frame(width: 92, alignment: .trailing)
        }
        .font(.caption.weight(.semibold))
    }

    private var sortedUnits: [GeoUnitRecord] {
        units.sorted { lhs, rhs in
            switch sortMetric {
            case .area:
                if lhs.areaKm2.value == rhs.areaKm2.value {
                    return lhs.name < rhs.name
                }
                return lhs.areaKm2.value > rhs.areaKm2.value
            case .population:
                if lhs.population.value == rhs.population.value {
                    return lhs.name < rhs.name
                }
                return lhs.population.value > rhs.population.value
            }
        }
    }

    private var referenceSummary: String {
        let areaDates = Array(Set(units.map { $0.areaKm2.refDate })).sorted()
        let popDates = Array(Set(units.map { $0.population.refDate })).sorted()
        return "Area refs: \(areaDates.joined(separator: ", ")) | Population refs: \(popDates.joined(separator: ", "))"
    }
}
