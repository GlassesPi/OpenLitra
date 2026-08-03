import SwiftUI

struct ContentView: View {
    @StateObject private var controller = LitraController()

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientLightBackdrop(isConnected: controller.isConnected)
                    .ignoresSafeArea()

                ScrollView {
                    LiquidGlassGroup(spacing: 24) {
                        VStack(spacing: 24) {
                            hero

                            if let state = controller.lightState {
                                controls(for: state)
                            } else {
                                connectionPrompt
                            }

                            diagnostics
                        }
                        .frame(maxWidth: 680)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 28)
                        .frame(maxWidth: .infinity)
                    }
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("OpenLitra")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    LiquidToolbarButton(
                        title: controller.isProbing ? "Probing" : "Reconnect",
                        systemImage: controller.isProbing ? "antenna.radiowaves.left.and.right" : "arrow.clockwise",
                        isDisabled: controller.isProbing,
                        action: controller.startProbe
                    )
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 680)
        #endif
        .task {
            controller.startProbe()
        }
    }

    private var hero: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(controller.isConnected ? Color.yellow.opacity(0.18) : Color.secondary.opacity(0.08))
                    .frame(width: 118, height: 118)
                    .blur(radius: controller.isConnected ? 12 : 4)

                Image(systemName: controller.isConnected ? "lightbulb.led.fill" : "lightbulb.led")
                    .font(.system(size: 56, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(controller.isConnected ? .yellow : .secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 132, height: 132)
            .liquidGlass(.regular, tint: controller.isConnected ? .yellow.opacity(0.14) : nil, shape: .circle)

            VStack(spacing: 7) {
                Text("Litra Beam LX")
                    .font(.largeTitle.weight(.semibold))
                    .tracking(-0.8)

                HStack(spacing: 7) {
                    Circle()
                        .fill(controller.isConnected ? .green : .secondary)
                        .frame(width: 8, height: 8)
                    Text(controller.status)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            }
        }
        .padding(.vertical, 8)
        .animation(.smooth(duration: 0.35), value: controller.isConnected)
    }

    private var connectionPrompt: some View {
        VStack(spacing: 18) {
            Label("Connect your light", systemImage: "wave.3.right")
                .font(.title3.weight(.semibold))

            Text("OpenLitra will find a paired Litra Beam LX and inspect its HID++ controls.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            LiquidActionButton(
                title: controller.isProbing ? "Looking for light…" : "Connect",
                systemImage: "antenna.radiowaves.left.and.right",
                isDisabled: controller.isProbing,
                action: controller.startProbe
            )
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .liquidGlass(.regular, shape: .roundedRectangle(30))
    }

    @ViewBuilder
    private func controls(for state: LitraState) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: state.isPoweredOn ? "sun.max.fill" : "sun.max")
                    .font(.title2)
                    .foregroundStyle(state.isPoweredOn ? .yellow : .secondary)
                    .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text("White Light")
                        .font(.headline)
                    Text(state.isPoweredOn ? "On" : "Off")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle(
                    "White light",
                    isOn: Binding(
                        get: { state.isPoweredOn },
                        set: controller.setPower
                    )
                )
                .labelsHidden()
                .tint(.yellow)
            }
            .padding(.bottom, 24)

            Divider()

            LightSlider(
                title: "Brightness",
                valueLabel: "\(state.brightness) lm",
                systemImage: "sun.max",
                tint: .yellow,
                value: Binding(
                    get: { Double(state.brightness) },
                    set: { controller.setBrightness(UInt16($0.rounded())) }
                ),
                range: Double(state.brightnessRange.lowerBound)...Double(state.brightnessRange.upperBound),
                step: Double(max(state.brightnessStep, 1))
            )
            .padding(.vertical, 24)

            Divider()

            LightSlider(
                title: "Colour Temperature",
                valueLabel: "\(state.colorTemperature) K",
                systemImage: "thermometer.medium",
                tint: temperatureTint(for: state.colorTemperature),
                value: Binding(
                    get: { Double(state.colorTemperature) },
                    set: { controller.setColorTemperature(UInt16($0.rounded())) }
                ),
                range: Double(state.colorTemperatureRange.lowerBound)...Double(state.colorTemperatureRange.upperBound),
                step: Double(max(state.colorTemperatureStep, 1))
            )
            .padding(.top, 24)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .liquidGlass(.regular, tint: state.isPoweredOn ? .yellow.opacity(0.06) : nil, shape: .roundedRectangle(30))
        .disabled(!controller.isConnected)
        .animation(.smooth(duration: 0.25), value: state.isPoweredOn)
    }

    private var diagnostics: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 9) {
                ForEach(controller.log.indices, id: \.self) { index in
                    Text(controller.log[index])
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if controller.log.isEmpty {
                    Text("No connection details yet.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.top, 16)
        } label: {
            Label("Connection Details", systemImage: "waveform.path.ecg")
                .font(.subheadline.weight(.medium))
        }
        .padding(20)
        .liquidGlass(.clear, shape: .roundedRectangle(24))
    }

    private func temperatureTint(for kelvin: UInt16) -> Color {
        let minimum = 2_700.0
        let maximum = 6_500.0
        let progress = min(max((Double(kelvin) - minimum) / (maximum - minimum), 0), 1)
        return Color(hue: 0.09 + progress * 0.50, saturation: 0.72, brightness: 1)
    }
}

private struct LightSlider: View {
    let title: String
    let valueLabel: String
    let systemImage: String
    let tint: Color
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double

    var body: some View {
        VStack(spacing: 15) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .foregroundStyle(tint)
                    .frame(width: 22)
                Text(title)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text(valueLabel)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }

            Slider(value: $value, in: range, step: step)
                .tint(tint)
        }
    }
}

private struct AmbientLightBackdrop: View {
    let isConnected: Bool

    var body: some View {
        ZStack {
            Color.primary.opacity(0.025)

            Circle()
                .fill(Color.cyan.opacity(0.15))
                .frame(width: 460, height: 460)
                .blur(radius: 90)
                .offset(x: -190, y: -250)

            Circle()
                .fill((isConnected ? Color.yellow : Color.indigo).opacity(0.16))
                .frame(width: 420, height: 420)
                .blur(radius: 100)
                .offset(x: 210, y: 230)

            Capsule()
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0), .white.opacity(0.10), .white.opacity(0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: 620, height: 90)
                .rotationEffect(.degrees(-28))
                .blur(radius: 18)
        }
        .animation(.smooth(duration: 0.8), value: isConnected)
    }
}

private enum LiquidGlassShape {
    case circle
    case roundedRectangle(CGFloat)
}

private enum LiquidGlassKind {
    case regular
    case clear
}

private extension View {
    @ViewBuilder
    func liquidGlass(_ kind: LiquidGlassKind, tint: Color? = nil, shape: LiquidGlassShape) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            switch (kind, shape) {
            case (.regular, .circle):
                glassEffect(.regular.tint(tint), in: Circle())
            case (.clear, .circle):
                glassEffect(.clear.tint(tint), in: Circle())
            case (.regular, .roundedRectangle(let radius)):
                glassEffect(.regular.tint(tint), in: .rect(cornerRadius: radius))
            case (.clear, .roundedRectangle(let radius)):
                glassEffect(.clear.tint(tint), in: .rect(cornerRadius: radius))
            }
        } else {
            switch shape {
            case .circle:
                background(.regularMaterial, in: Circle())
            case .roundedRectangle(let radius):
                background(.regularMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            }
        }
    }
}

private struct LiquidGlassGroup<Content: View>: View {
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

private struct LiquidActionButton: View {
    let title: String
    let systemImage: String
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(action: action) {
                Label(title, systemImage: systemImage)
                    .frame(minWidth: 160)
            }
            .buttonStyle(.glassProminent)
            .disabled(isDisabled)
        } else {
            Button(action: action) {
                Label(title, systemImage: systemImage)
                    .frame(minWidth: 160)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isDisabled)
        }
    }
}

private struct LiquidToolbarButton: View {
    let title: String
    let systemImage: String
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(action: action) {
                Label(title, systemImage: systemImage)
            }
            .buttonStyle(.glass)
            .disabled(isDisabled)
        } else {
            Button(action: action) {
                Label(title, systemImage: systemImage)
            }
            .disabled(isDisabled)
        }
    }
}

#Preview {
    ContentView()
}
