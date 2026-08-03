#if os(macOS)
import Foundation
import IOKit.hid

private func openLitraInputReportCallback(
    context: UnsafeMutableRawPointer?,
    result: IOReturn,
    sender: UnsafeMutableRawPointer?,
    type: IOHIDReportType,
    reportID: UInt32,
    report: UnsafeMutablePointer<UInt8>,
    reportLength: CFIndex
) {
    guard let context else { return }
    let probe = Unmanaged<MacHIDProbe>.fromOpaque(context).takeUnretainedValue()
    let bytes = Array(UnsafeBufferPointer(start: report, count: reportLength))
    Task { @MainActor in
        probe.receivedReport(id: UInt8(reportID), bytes: bytes, result: result)
    }
}

@MainActor
final class MacHIDProbe: LitraDiscoveryProbe {
    var onEvent: ((ProbeEvent) -> Void)?

    private enum Query: CaseIterable {
        case power
        case brightnessInfo
        case brightness
        case temperatureInfo
        case temperature

        var function: UInt8 {
            switch self {
            case .power: 0
            case .brightnessInfo: 2
            case .brightness: 3
            case .temperatureInfo: 7
            case .temperature: 8
            }
        }
    }

    private var manager: IOHIDManager?
    private var device: IOHIDDevice?
    private var inputBuffer: UnsafeMutablePointer<UInt8>?
    private var illuminationFeatureIndex: UInt8?
    private var queryQueue: [Query] = []
    private var pendingQuery: Query?
    private var state = LitraState()

    func start() {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = manager

        IOHIDManagerSetDeviceMatching(manager, [
            kIOHIDVendorIDKey: 0x046D,
            kIOHIDProductIDKey: 0xB903
        ] as CFDictionary)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)

        let managerResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        guard managerResult == kIOReturnSuccess else {
            emit(.failed("Unable to open the macOS HID manager (\(managerResult))."))
            return
        }

        guard let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>,
              let device = devices.first else {
            emit(.failed("Litra Beam LX is not connected to this Mac."))
            return
        }
        self.device = device

        let deviceResult = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        guard deviceResult == kIOReturnSuccess else {
            emit(.failed("The light's HID channel could not be opened (\(deviceResult)). Quit Logi Tune and retry."))
            return
        }

        let inputBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
        inputBuffer.initialize(repeating: 0, count: 64)
        self.inputBuffer = inputBuffer
        IOHIDDeviceRegisterInputReportCallback(
            device,
            inputBuffer,
            64,
            openLitraInputReportCallback,
            Unmanaged.passUnretained(self).toOpaque()
        )

        emitProperty("Product", key: kIOHIDProductKey, device: device)
        emitProperty("Transport", key: kIOHIDTransportKey, device: device)
        emit(.message("Discovering HID++ illumination feature 0x1990"))

        do {
            try send(.rootGetFeature(LitraIllumination.featureID))
        } catch {
            emit(.failed("Could not construct the HID++ feature query: \(error)"))
        }
    }

    func stop() {
        if let device {
            IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        if let manager {
            IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        inputBuffer?.deinitialize(count: 64)
        inputBuffer?.deallocate()
        inputBuffer = nil
        device = nil
        manager = nil
    }

    func setPower(_ isOn: Bool) {
        guard let featureIndex = illuminationFeatureIndex else { return }
        do {
            try send(LitraIllumination.setPower(isOn, featureIndex: featureIndex))
            state.isPoweredOn = isOn
            emit(.state(state))
        } catch {
            emit(.failed("Power command failed: \(error)"))
        }
    }

    func setBrightness(_ lumens: UInt16) {
        guard let featureIndex = illuminationFeatureIndex else { return }
        let value = min(max(lumens, state.brightnessRange.lowerBound), state.brightnessRange.upperBound)
        do {
            try send(LitraIllumination.setBrightness(value, featureIndex: featureIndex))
            state.brightness = value
            emit(.state(state))
        } catch {
            emit(.failed("Brightness command failed: \(error)"))
        }
    }

    func setColorTemperature(_ kelvin: UInt16) {
        guard let featureIndex = illuminationFeatureIndex else { return }
        let value = min(max(kelvin, state.colorTemperatureRange.lowerBound), state.colorTemperatureRange.upperBound)
        do {
            try send(LitraIllumination.setColorTemperature(value, featureIndex: featureIndex))
            state.colorTemperature = value
            emit(.state(state))
        } catch {
            emit(.failed("Colour temperature command failed: \(error)"))
        }
    }

    func receivedReport(id reportID: UInt8, bytes: [UInt8], result: IOReturn) {
        guard result == kIOReturnSuccess, reportID == HIDPlusPlusMessage.reportID else { return }

        let payload: ArraySlice<UInt8>
        if bytes.count == 20, bytes.first == HIDPlusPlusMessage.reportID {
            payload = bytes.dropFirst()
        } else if bytes.count >= 19 {
            payload = bytes.prefix(19)
        } else {
            return
        }

        let data = Array(payload)
        guard data.count == 19, data[0] == 0xFF else { return }
        let featureIndex = data[1]
        let function = data[2] >> 4
        let softwareID = data[2] & 0x0F
        let parameters = Array(data[3...])

        guard softwareID == 0x0A else { return }

        if featureIndex == 0, function == 0 {
            let discoveredIndex = parameters[0]
            guard discoveredIndex != 0 else {
                emit(.failed("This light did not expose HID++ feature 0x1990."))
                return
            }
            illuminationFeatureIndex = discoveredIndex
            emit(.message("Feature 0x1990 is at runtime index 0x\(String(format: "%02X", discoveredIndex))"))
            queryQueue = Query.allCases
            sendNextQuery()
            return
        }

        guard featureIndex == illuminationFeatureIndex,
              let query = pendingQuery,
              function == query.function else { return }

        apply(parameters: parameters, for: query)
        pendingQuery = nil
        sendNextQuery()
    }

    private func sendNextQuery() {
        guard pendingQuery == nil else { return }
        guard !queryQueue.isEmpty else {
            emit(.state(state))
            emit(.connected("Connected through macOS HID++"))
            return
        }
        guard let featureIndex = illuminationFeatureIndex else { return }

        let query = queryQueue.removeFirst()
        pendingQuery = query
        do {
            try send(HIDPlusPlusMessage(featureIndex: featureIndex, function: query.function))
        } catch {
            emit(.failed("HID++ state query failed: \(error)"))
        }
    }

    private func apply(parameters: [UInt8], for query: Query) {
        switch query {
        case .power:
            state.isPoweredOn = parameters[0] & 1 == 1
        case .brightnessInfo:
            let minimum = uint16(parameters[1], parameters[2])
            let maximum = uint16(parameters[3], parameters[4])
            let resolution = uint16(parameters[5], parameters[6])
            if minimum <= maximum {
                state.brightnessRange = minimum...maximum
                state.brightnessStep = max(resolution, 1)
            }
        case .brightness:
            state.brightness = uint16(parameters[0], parameters[1])
        case .temperatureInfo:
            let minimum = uint16(parameters[1], parameters[2])
            let maximum = uint16(parameters[3], parameters[4])
            let resolution = uint16(parameters[5], parameters[6])
            if minimum <= maximum {
                state.colorTemperatureRange = minimum...maximum
                state.colorTemperatureStep = max(resolution, 1)
            }
        case .temperature:
            state.colorTemperature = uint16(parameters[0], parameters[1])
        }
        emit(.state(state))
    }

    private func send(_ message: HIDPlusPlusMessage) throws {
        guard let device else {
            emit(.failed("The light disconnected."))
            return
        }
        let report = message.report
        let result = report.withUnsafeBytes { rawBuffer -> IOReturn in
            guard let baseAddress = rawBuffer.bindMemory(to: UInt8.self).baseAddress else {
                return kIOReturnBadArgument
            }
            return IOHIDDeviceSetReport(
                device,
                kIOHIDReportTypeOutput,
                CFIndex(HIDPlusPlusMessage.reportID),
                baseAddress,
                report.count
            )
        }
        guard result == kIOReturnSuccess else {
            emit(.failed("Sending the HID++ report failed (\(result)). Quit Logi Tune and retry."))
            return
        }
    }

    private func emitProperty(_ label: String, key: String, device: IOHIDDevice) {
        guard let value = IOHIDDeviceGetProperty(device, key as CFString) else { return }
        emit(.message("\(label): \(value)"))
    }

    private func emit(_ event: ProbeEvent) {
        switch event {
        case .message(let text), .connected(let text), .failed(let text):
            print("[OpenLitra] \(text)")
        case .state(let state):
            print("[OpenLitra] state power=\(state.isPoweredOn) brightness=\(state.brightness) temperature=\(state.colorTemperature)")
        }
        onEvent?(event)
    }

    private func uint16(_ high: UInt8, _ low: UInt8) -> UInt16 {
        (UInt16(high) << 8) | UInt16(low)
    }
}
#endif
