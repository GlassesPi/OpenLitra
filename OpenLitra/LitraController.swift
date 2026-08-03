import Foundation

@MainActor
final class LitraController: ObservableObject {
    @Published private(set) var status = "Ready to inspect the light"
    @Published private(set) var log: [String] = []
    @Published private(set) var isProbing = false
    @Published private(set) var isConnected = false
    @Published private(set) var lightState: LitraState?

    private var probe: (any LitraDiscoveryProbe)?

    func startProbe() {
        guard !isProbing else { return }

        probe?.stop()
        log.removeAll()
        isConnected = false
        lightState = nil
        isProbing = true
        status = "Looking for Litra Beam LX…"

        #if os(macOS)
        let newProbe: any LitraDiscoveryProbe = MacHIDProbe()
        #else
        let newProbe: any LitraDiscoveryProbe = CoreBluetoothHIDProbe()
        #endif

        newProbe.onEvent = { [weak self] event in
            guard let self else { return }
            self.handle(event)
        }
        probe = newProbe
        newProbe.start()
    }

    private func handle(_ event: ProbeEvent) {
        switch event {
        case .message(let message):
            log.append(message)
        case .connected(let message):
            isConnected = true
            isProbing = false
            status = message
            log.append(message)
        case .state(let state):
            lightState = state
        case .failed(let message):
            isProbing = false
            status = message
            log.append("Error: \(message)")
        }
    }

    func setPower(_ isOn: Bool) {
        probe?.setPower(isOn)
    }

    func setBrightness(_ lumens: UInt16) {
        if lightState?.isPoweredOn == false {
            probe?.setPower(true)
        }
        probe?.setBrightness(lumens)
    }

    func setColorTemperature(_ kelvin: UInt16) {
        probe?.setColorTemperature(kelvin)
    }
}
