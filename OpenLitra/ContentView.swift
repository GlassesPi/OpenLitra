import SwiftUI

struct ContentView: View {
    @StateObject private var controller = LitraController()

    var body: some View {
        NavigationStack {
            ZStack {
                HomeBackdrop(isActive: controller.lightState?.isPoweredOn == true)
                    .ignoresSafeArea()

                ScrollView {
                    GlassGroup(spacing: 20) {
                        VStack(spacing: 20) {
                            if let state = controller.lightState {
                                accessoryCard(for: state)
                            } else {
                                connectionCard
                            }

                            technicalDetails
                        }
                        .frame(maxWidth: 700)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 24)
                        .frame(maxWidth: .infinity)
                    }
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("OpenLitra")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    GlassToolbarButton(
                        isLoading: controller.isProbing,
                        action: controller.startProbe
                    )
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 500, minHeight: 620)
        #endif
        .task {
            controller.startProbe()
        }
    }

    @ViewBuilder
    private func accessoryCard(for state: LitraState) -> some View {
        VStack(spacing: 24) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .fill(state.isPoweredOn ? Color.yellow : Color.secondary.opacity(0.16))

                    Image(systemName: state.isPoweredOn ? "lightbulb.led.fill" : "lightbulb.led")
                        .font(.system(size: 30, weight: .medium))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(state.isPoweredOn ? .white : .secondary)
                        .contentTransition(.symbolEffect(.replace))
                }
                .frame(width: 64, height: 64)
                .shadow(color: state.isPoweredOn ? .yellow.opacity(0.28) : .clear, radius: 16, y: 6)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Litra Beam LX")
                        .font(.title3.weight(.semibold))

                    Label(
                        controller.isConnected ? "Connected" : "Not Connected",
                        systemImage: controller.isConnected ? "checkmark.circle.fill" : "exclamationmark.circle"
                    )
                    .font(.subheadline)
                    .foregroundStyle(controller.isConnected ? .green : .secondary)
                }

                Spacer(minLength: 8)

                Toggle(
                    "White light",
                    isOn: Binding(
                        get: { state.isPoweredOn },
                        set: controller.setPower
                    )
                )
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(.yellow)
                .controlSize(.large)
            }

            Divider()

            NativeControlSlider(
                title: "Brightness",
                valueText: "\(state.brightness) lm",
                systemImage: "sun.max.fill",
                minimumImage: "sun.min",
                maximumImage: "sun.max.fill",
                tint: .yellow,
                value: Binding(
                    get: { Double(state.brightness) },
                    set: { controller.setBrightness(UInt16($0.rounded())) }
                ),
                range: Double(state.brightnessRange.lowerBound)...Double(state.brightnessRange.upperBound),
                step: Double(max(state.brightnessStep, 1))
            )

            Divider()

            NativeControlSlider(
                title: "Colour Temperature",
                valueText: "\(state.colorTemperature) K",
                systemImage: "thermometer.medium",
                minimumImage: "sunset.fill",
                maximumImage: "snowflake",
                tint: temperatureTint(for: state.colorTemperature),
                value: Binding(
                    get: { Double(state.colorTemperature) },
                    set: { controller.setColorTemperature(UInt16($0.rounded())) }
                ),
                range: Double(state.colorTemperatureRange.lowerBound)...Double(state.colorTemperatureRange.upperBound),
                step: Double(max(state.colorTemperatureStep, 1))
            )
        }
        .padding(26)
        .frame(maxWidth: .infinity)
        .homeGlass(tint: state.isPoweredOn ? .yellow.opacity(0.08) : nil, cornerRadius: 32)
        .disabled(!controller.isConnected)
        .animation(.smooth(duration: 0.3), value: state.isPoweredOn)
    }

    private var connectionCard: some View {
        VStack(spacing: 18) {
            Image(systemName: "lightbulb.slash")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.secondary)

            VStack(spacing: 6) {
                Text("Light Not Connected")
                    .font(.title3.weight(.semibold))
                Text("Make sure the Litra Beam LX is paired and available.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            GlassConnectButton(
                isLoading: controller.isProbing,
                action: controller.startProbe
            )
        }
        .padding(30)
        .frame(maxWidth: .infinity)
        .homeGlass(cornerRadius: 32)
    }

    private var technicalDetails: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                if controller.log.isEmpty {
                    Text("No connection details yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(controller.log.indices, id: \.self) { index in
                        Text(controller.log[index])
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.top, 14)
        } label: {
            Label("Connection Details", systemImage: "waveform.path.ecg")
                .font(.subheadline.weight(.medium))
        }
        .padding(18)
        .homeGlass(kind: .clear, cornerRadius: 22)
    }

    private func temperatureTint(for kelvin: UInt16) -> Color {
        let minimum = 2_700.0
        let maximum = 6_500.0
        let progress = min(max((Double(kelvin) - minimum) / (maximum - minimum), 0), 1)
        return Color(hue: 0.09 + progress * 0.50, saturation: 0.72, brightness: 1)
    }
}

private struct NativeControlSlider: View {
    let title: String
    let valueText: String
    let systemImage: String
    let minimumImage: String
    let maximumImage: String
    let tint: Color
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            LabeledContent {
                Text(valueText)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            } label: {
                Label(title, systemImage: systemImage)
                    .font(.headline)
                    .foregroundStyle(.primary)
            }

            Slider(
                value: $value,
                in: range,
                step: step,
                minimumValueLabel: Image(systemName: minimumImage),
                maximumValueLabel: Image(systemName: maximumImage)
            ) {
                Text(title)
            }
            .tint(tint)
            .controlSize(.large)
        }
    }
}

private struct HomeBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    let isActive: Bool

    var body: some View {
        ZStack {
            colorScheme == .dark ? Color.black : Color.white

            Circle()
                .fill(Color.cyan.opacity(colorScheme == .dark ? 0.22 : 0.14))
                .frame(width: 500, height: 500)
                .blur(radius: 105)
                .offset(x: -230, y: -270)

            Circle()
                .fill((isActive ? Color.yellow : Color.indigo).opacity(colorScheme == .dark ? 0.24 : 0.16))
                .frame(width: 480, height: 480)
                .blur(radius: 110)
                .offset(x: 240, y: 260)

            LinearGradient(
                colors: [.clear, Color.purple.opacity(0.06), .clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .animation(.smooth(duration: 0.7), value: isActive)
    }
}

private enum HomeGlassKind {
    case regular
    case clear
}

private extension View {
    @ViewBuilder
    func homeGlass(
        kind: HomeGlassKind = .regular,
        tint: Color? = nil,
        cornerRadius: CGFloat
    ) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            switch kind {
            case .regular:
                glassEffect(.regular.tint(tint), in: .rect(cornerRadius: cornerRadius))
            case .clear:
                glassEffect(.clear.tint(tint), in: .rect(cornerRadius: cornerRadius))
            }
        } else {
            background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

private struct GlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

private struct GlassToolbarButton: View {
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            button
                .buttonStyle(.glass)
        } else {
            button
        }
    }

    private var button: some View {
        Button(action: action) {
            Label(
                isLoading ? "Connecting" : "Reconnect",
                systemImage: isLoading ? "antenna.radiowaves.left.and.right" : "arrow.clockwise"
            )
        }
        .disabled(isLoading)
    }
}

private struct GlassConnectButton: View {
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            button
                .buttonStyle(.glassProminent)
        } else {
            button
                .buttonStyle(.borderedProminent)
        }
    }

    private var button: some View {
        Button(action: action) {
            Label(
                isLoading ? "Connecting…" : "Connect",
                systemImage: "antenna.radiowaves.left.and.right"
            )
            .frame(minWidth: 150)
        }
        .disabled(isLoading)
    }
}

#Preview {
    ContentView()
}
