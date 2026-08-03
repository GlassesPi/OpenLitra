#if os(iOS)
@preconcurrency import CoreBluetooth
import Foundation

@MainActor
final class CoreBluetoothHIDProbe: NSObject, LitraDiscoveryProbe {
    var onEvent: ((ProbeEvent) -> Void)?

    private var central: CBCentralManager?
    private var light: CBPeripheral?

    func start() {
        onEvent?(.message("Starting Bluetooth Low Energy scan"))
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func stop() {
        central?.stopScan()
        if let light {
            central?.cancelPeripheralConnection(light)
        }
        light = nil
        central = nil
    }

    private func describe(_ properties: CBCharacteristicProperties) -> String {
        var names: [String] = []
        if properties.contains(.read) { names.append("read") }
        if properties.contains(.write) { names.append("write") }
        if properties.contains(.writeWithoutResponse) { names.append("writeWithoutResponse") }
        if properties.contains(.notify) { names.append("notify") }
        if properties.contains(.indicate) { names.append("indicate") }
        return names.isEmpty ? "none" : names.joined(separator: ", ")
    }
}

extension CoreBluetoothHIDProbe: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            onEvent?(.message("Bluetooth is powered on"))
            central.scanForPeripherals(withServices: nil)
        case .unauthorized:
            onEvent?(.failed("Bluetooth access is not authorised for OpenLitra."))
        case .unsupported:
            onEvent?(.failed("This device does not support Bluetooth Low Energy."))
        case .poweredOff:
            onEvent?(.failed("Bluetooth is turned off."))
        default:
            onEvent?(.message("Waiting for Bluetooth (state \(central.state.rawValue))"))
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let advertisedName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = peripheral.name ?? advertisedName ?? ""
        guard name.localizedCaseInsensitiveContains("Litra Beam LX") else { return }

        onEvent?(.message("Discovered \(name), RSSI \(RSSI) dBm"))
        central.stopScan()
        light = peripheral
        peripheral.delegate = self
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        onEvent?(.message("BLE connection established"))
        peripheral.discoverServices(nil)
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: (any Error)?
    ) {
        onEvent?(.failed("Could not connect: \(error?.localizedDescription ?? "unknown error")"))
    }
}

extension CoreBluetoothHIDProbe: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        if let error {
            onEvent?(.failed("Service discovery failed: \(error.localizedDescription)"))
            return
        }

        let services = peripheral.services ?? []
        for service in services {
            onEvent?(.message("Service \(service.uuid.uuidString)"))
            peripheral.discoverCharacteristics(nil, for: service)
        }

        if services.isEmpty {
            onEvent?(.failed("The light exposed no BLE services."))
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: (any Error)?
    ) {
        if let error {
            onEvent?(.message("Characteristic discovery failed for \(service.uuid): \(error.localizedDescription)"))
            return
        }

        for characteristic in service.characteristics ?? [] {
            onEvent?(.message("  Characteristic \(characteristic.uuid.uuidString): \(describe(characteristic.properties))"))
            peripheral.discoverDescriptors(for: characteristic)
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverDescriptorsFor characteristic: CBCharacteristic,
        error: (any Error)?
    ) {
        guard error == nil else { return }
        for descriptor in characteristic.descriptors ?? [] {
            onEvent?(.message("    Descriptor \(descriptor.uuid.uuidString)"))
            peripheral.readValue(for: descriptor)
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor descriptor: CBDescriptor,
        error: (any Error)?
    ) {
        guard error == nil else { return }
        if let data = descriptor.value as? Data {
            let hex = data.map { String(format: "%02X", $0) }.joined(separator: " ")
            onEvent?(.message("    \(descriptor.uuid.uuidString) value: \(hex)"))
        } else if let value = descriptor.value {
            onEvent?(.message("    \(descriptor.uuid.uuidString) value: \(value)"))
        }

        let allCharacteristics = peripheral.services?.flatMap { $0.characteristics ?? [] } ?? []
        let pendingDescriptors = allCharacteristics.flatMap { $0.descriptors ?? [] }.contains { $0.value == nil }
        if !pendingDescriptors {
            let reportCharacteristics = allCharacteristics.filter { $0.uuid == CBUUID(string: "2A4D") }
            onEvent?(.message("Found \(reportCharacteristics.count) HID Report characteristics"))
            onEvent?(.connected("Connected and BLE HID reports discovered"))
        }
    }
}
#endif

