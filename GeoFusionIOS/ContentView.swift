import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = AppViewModel()
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading {
                    SplashLoadingView()
                } else if let loadError = viewModel.loadError {
                    VStack(spacing: 12) {
                        Text(loadError)
                            .foregroundStyle(.red)
                        Button("Retry") {
                            viewModel.reloadRegistries()
                        }
                    }
                } else {
                    mainLayout
                }
            }
            .navigationTitle("GeoFusionIOS")
            .navigationBarTitleDisplayMode(.inline)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.systemGroupedBackground))
        }
    }

    private var mainLayout: some View {
        ScrollView {
            VStack(spacing: 12) {
                header

                if viewModel.selectedScope == .china {
                    ChinaPanelsView(viewModel: viewModel)
                }

                if horizontalSizeClass == .regular {
                    HStack(alignment: .top, spacing: 12) {
                        QuizCardView(viewModel: viewModel)
                            .frame(maxWidth: .infinity)
                        SidePanelView(viewModel: viewModel)
                            .frame(width: 320)
                    }
                } else {
                    QuizCardView(viewModel: viewModel)
                    SidePanelView(viewModel: viewModel)
                }
            }
            .padding(.bottom, 12)
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                scopeButton(scope: .world)
                scopeButton(scope: .china)
            }

            HStack(spacing: 8) {
                ForEach(ChinaPanelSelection.allCases) { panel in
                    Button {
                        viewModel.selectedPanel = panel
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: panel.icon)
                                .font(.callout.weight(.semibold))
                            Text(panel.title)
                                .font(.caption2)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .tint(viewModel.selectedPanel == panel ? .accentColor : .gray)
                    .disabled(viewModel.selectedScope != .china)
                    .accessibilityLabel(panel.title)
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 3, x: 0, y: 2)
        )
    }

    private func scopeButton(scope: GeoScope) -> some View {
        Button {
            viewModel.selectedScope = scope
        } label: {
            Text(scope.title)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 38)
        }
        .buttonStyle(.borderedProminent)
        .tint(viewModel.selectedScope == scope ? .accentColor : .gray)
        .accessibilityLabel(scope.title)
    }
}

private struct SplashLoadingView: View {
    @State private var spin = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.09, blue: 0.16),
                    Color(red: 0.07, green: 0.17, blue: 0.29),
                    Color(red: 0.03, green: 0.11, blue: 0.20)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color.cyan.opacity(0.14))
                .frame(width: 260, height: 260)
                .blur(radius: 18)
                .offset(x: -120, y: -220)

            Circle()
                .fill(Color.blue.opacity(0.16))
                .frame(width: 220, height: 220)
                .blur(radius: 18)
                .offset(x: 130, y: 240)

            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.24), lineWidth: 10)
                        .frame(width: 116, height: 116)

                    Circle()
                        .trim(from: 0.08, to: 0.84)
                        .stroke(
                            AngularGradient(
                                colors: [.cyan, .blue, .white.opacity(0.9), .cyan],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round)
                        )
                        .frame(width: 116, height: 116)
                        .rotationEffect(.degrees(spin ? 360 : 0))

                    Image(systemName: "globe.americas.fill")
                        .font(.system(size: 42, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                        .scaleEffect(pulse ? 1.04 : 0.96)
                }

                Text("GeoFusionIOS")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text("Loading geographic registries")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.78))

                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.2)
            }
            .padding(.horizontal, 24)
        }
        .onAppear {
            withAnimation(.linear(duration: 1.6).repeatForever(autoreverses: false)) {
                spin = true
            }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("GeoFusionIOS loading screen")
        .accessibilityHint("The app is loading geographic registries")
    }
}
