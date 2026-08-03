import SwiftUI

struct ContentView: View {
    @StateObject private var controller = LitraController()

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: controller.isConnected ? "lightbulb.led.fill" : "lightbulb.led")
                    .font(.system(size: 58))
                    .foregroundStyle(controller.isConnected ? .yellow : .secondary)

                VStack(spacing: 6) {
                    Text("Litra Beam LX")
                        .font(.title2.weight(.semibold))
                    Text(controller.status)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Button(controller.isProbing ? "Probing…" : "Probe for light") {
                    controller.startProbe()
                }
                .buttonStyle(.borderedProminent)
                .disabled(controller.isProbing)

                if let state = controller.lightState {
                    controls(for: state)
                }

                List(controller.log.indices, id: \.self) { index in
                    Text(controller.log[index])
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                }
                .overlay {
                    if controller.log.isEmpty {
                        ContentUnavailableView(
                            "No probe results",
                            systemImage: "antenna.radiowaves.left.and.right",
                            description: Text("Run the probe to inspect the connected light without changing its settings.")
                        )
                    }
                }
            }
            .padding()
            .navigationTitle("OpenLitra")
        }
        .task {
            controller.startProbe()
        }
    }

    @ViewBuilder
    private func controls(for state: LitraState) -> some View {
        VStack(spacing: 18) {
            Toggle(
                "White light",
                isOn: Binding(
                    get: { state.isPoweredOn },
                    set: controller.setPower
                )
            )

            VStack(alignment: .leading) {
                HStack {
                    Text("Brightness")
                    Spacer()
                    Text("\(state.brightness) lm")
                        .foregroundStyle(.secondary)
                }
                Slider(
                    value: Binding(
                        get: { Double(state.brightness) },
                        set: { controller.setBrightness(UInt16($0.rounded())) }
                    ),
                    in: Double(state.brightnessRange.lowerBound)...Double(state.brightnessRange.upperBound),
                    step: Double(max(state.brightnessStep, 1))
                )
            }

            VStack(alignment: .leading) {
                HStack {
                    Text("Colour temperature")
                    Spacer()
                    Text("\(state.colorTemperature) K")
                        .foregroundStyle(.secondary)
                }
                Slider(
                    value: Binding(
                        get: { Double(state.colorTemperature) },
                        set: { controller.setColorTemperature(UInt16($0.rounded())) }
                    ),
                    in: Double(state.colorTemperatureRange.lowerBound)...Double(state.colorTemperatureRange.upperBound),
                    step: Double(max(state.colorTemperatureStep, 1))
                )
            }
        }
        .padding()
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    ContentView()
}
