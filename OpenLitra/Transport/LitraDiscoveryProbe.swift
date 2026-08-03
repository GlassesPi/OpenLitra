import Foundation

enum ProbeEvent: Sendable {
    case message(String)
    case connected(String)
    case state(LitraState)
    case failed(String)
}

struct LitraState: Equatable, Sendable {
    var isPoweredOn = false
    var brightness: UInt16 = 400
    var brightnessRange: ClosedRange<UInt16> = 20...400
    var brightnessStep: UInt16 = 1
    var colorTemperature: UInt16 = 3_900
    var colorTemperatureRange: ClosedRange<UInt16> = 2_700...6_500
    var colorTemperatureStep: UInt16 = 100
}

@MainActor
protocol LitraDiscoveryProbe: AnyObject {
    var onEvent: ((ProbeEvent) -> Void)? { get set }
    func start()
    func stop()
    func setPower(_ isOn: Bool)
    func setBrightness(_ lumens: UInt16)
    func setColorTemperature(_ kelvin: UInt16)
}

extension LitraDiscoveryProbe {
    func setPower(_ isOn: Bool) {}
    func setBrightness(_ lumens: UInt16) {}
    func setColorTemperature(_ kelvin: UInt16) {}
}
