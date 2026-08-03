import SwiftUI
#if os(macOS)
import AppKit
#endif

struct ContentView: View {
    @StateObject private var controller = LitraController()

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidBackdrop()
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
        VStack(spacing: 22) {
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

            HStack(spacing: 18) {
                HomeTubeSlider(
                    title: "Brightness",
                    systemImage: "sun.max.fill",
                    style: .brightness,
                    valueText: { "\(Int($0.rounded())) lm" },
                    value: Binding(
                        get: { Double(state.brightness) },
                        set: { controller.setBrightness(UInt16($0.rounded())) }
                    ),
                    range: Double(state.brightnessRange.lowerBound)...Double(state.brightnessRange.upperBound),
                    step: Double(max(state.brightnessStep, 1))
                )
                .frame(width: 118)

                HomeTubeSlider(
                    title: "Colour Temperature",
                    systemImage: "thermometer.medium",
                    style: .temperature,
                    valueText: { "\(Int($0.rounded())) K" },
                    value: Binding(
                        get: { Double(state.colorTemperature) },
                        set: { controller.setColorTemperature(UInt16($0.rounded())) }
                    ),
                    range: Double(state.colorTemperatureRange.lowerBound)...Double(state.colorTemperatureRange.upperBound),
                    step: Double(max(state.colorTemperatureStep, 1))
                )
                .frame(width: 118)
            }
            .frame(height: 286)
            .frame(maxWidth: .infinity)
        }
        .padding(26)
        .frame(maxWidth: .infinity)
        .homeGlass(cornerRadius: 32)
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
}

private enum TubeSliderStyle {
    case brightness
    case temperature
}

private struct HomeTubeSlider: View {
    let title: String
    let systemImage: String
    let style: TubeSliderStyle
    let valueText: (Double) -> String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double

    @State private var dragValue: Double?
    @State private var lastCommandTime = Date.distantPast

    private let commandInterval: TimeInterval = 1.0 / 20.0

    var body: some View {
        GeometryReader { geometry in
            let shape = RoundedRectangle(cornerRadius: 34, style: .continuous)
            let progress = normalizedValue

            ZStack {
                shape
                    .fill(.clear)
                    .homeGlass(kind: .clear, isInteractive: true, cornerRadius: 34)

                if style == .brightness {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        Rectangle()
                            .fill(Color.yellow.gradient)
                            .frame(height: geometry.size.height * progress)
                    }
                    .clipShape(shape)
                } else {
                    LinearGradient(
                        stops: [
                            .init(color: Color(red: 0.55, green: 0.72, blue: 1.0), location: 0),
                            .init(color: Color(red: 0.91, green: 0.94, blue: 1.0), location: 0.46),
                            .init(color: Color(red: 1.0, green: 0.77, blue: 0.48), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .clipShape(shape)

                    Capsule()
                        .fill(.white.opacity(0.92))
                        .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
                        .frame(height: 7)
                        .padding(.horizontal, 12)
                        .offset(y: (0.5 - progress) * max(geometry.size.height - 28, 0))
                }

                VStack(spacing: 5) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    Text(valueText(displayValue))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())

                    Spacer(minLength: 8)

                    Image(systemName: systemImage)
                        .font(.title2.weight(.semibold))
                }
                .foregroundStyle(style == .brightness && progress > 0.72 ? .black.opacity(0.78) : .primary)
                .padding(.vertical, 20)
            }
            .contentShape(shape)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        updateDrag(at: gesture.location.y, height: geometry.size.height)
                    }
                    .onEnded { gesture in
                        finishDrag(at: gesture.location.y, height: geometry.size.height)
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(valueText(displayValue))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment:
                    value = min(value + step, range.upperBound)
                case .decrement:
                    value = max(value - step, range.lowerBound)
                @unknown default:
                    break
                }
            }
        }
    }

    private var displayValue: Double {
        dragValue ?? value
    }

    private var normalizedValue: Double {
        guard range.upperBound > range.lowerBound else { return 0 }
        return min(max((displayValue - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
    }

    private func continuousValue(at yPosition: CGFloat, height: CGFloat) -> Double? {
        guard height > 0 else { return nil }
        let progress = min(max(1 - Double(yPosition / height), 0), 1)
        return range.lowerBound + progress * (range.upperBound - range.lowerBound)
    }

    private func steppedValue(_ rawValue: Double) -> Double {
        let stepsFromMinimum = ((rawValue - range.lowerBound) / step).rounded()
        let result = range.lowerBound + stepsFromMinimum * step
        return min(max(result, range.lowerBound), range.upperBound)
    }

    private func updateDrag(at yPosition: CGFloat, height: CGFloat) {
        guard let rawValue = continuousValue(at: yPosition, height: height) else { return }
        dragValue = rawValue

        let now = Date()
        guard now.timeIntervalSince(lastCommandTime) >= commandInterval else { return }
        lastCommandTime = now
        value = steppedValue(rawValue)
    }

    private func finishDrag(at yPosition: CGFloat, height: CGFloat) {
        guard let rawValue = continuousValue(at: yPosition, height: height) else {
            dragValue = nil
            return
        }

        let finalValue = steppedValue(rawValue)
        value = finalValue
        dragValue = finalValue
        lastCommandTime = .distantPast

        DispatchQueue.main.async {
            dragValue = nil
        }
    }
}

private struct LiquidBackdrop: View {
    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            #if os(macOS)
            .background(TransparentWindowSurface())
            #endif
    }
}

#if os(macOS)
private struct TransparentWindowSurface: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { configure(view.window) }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { configure(view.window) }
    }

    private func configure(_ window: NSWindow?) {
        window?.isOpaque = false
        window?.backgroundColor = .clear
        window?.titlebarAppearsTransparent = true
    }
}
#endif

private enum HomeGlassKind {
    case regular
    case clear
}

private extension View {
    @ViewBuilder
    func homeGlass(
        kind: HomeGlassKind = .regular,
        tint: Color? = nil,
        isInteractive: Bool = false,
        cornerRadius: CGFloat
    ) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            switch kind {
            case .regular:
                glassEffect(
                    .regular.tint(tint).interactive(isInteractive),
                    in: .rect(cornerRadius: cornerRadius)
                )
            case .clear:
                glassEffect(
                    .clear.tint(tint).interactive(isInteractive),
                    in: .rect(cornerRadius: cornerRadius)
                )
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
