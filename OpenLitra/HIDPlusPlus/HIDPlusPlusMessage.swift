import Foundation

enum HIDPlusPlusError: Error, Equatable {
    case invalidFunction(Int)
    case tooManyParameters(Int)
    case invalidPayloadLength(Int)
    case unexpectedReportID(UInt8)
}

/// A HID++ 2.0 extended message carried by Logitech HID report 0x11.
struct HIDPlusPlusMessage: Equatable, Sendable {
    static let reportID: UInt8 = 0x11
    static let payloadLength = 19
    static let parameterLength = 16

    let deviceIndex: UInt8
    let featureIndex: UInt8
    let function: UInt8
    let softwareID: UInt8
    let parameters: [UInt8]

    init(
        deviceIndex: UInt8 = 0xFF,
        featureIndex: UInt8,
        function: UInt8,
        softwareID: UInt8 = 0x0A,
        parameters: [UInt8] = []
    ) throws {
        guard function <= 0x0F else {
            throw HIDPlusPlusError.invalidFunction(Int(function))
        }
        guard parameters.count <= Self.parameterLength else {
            throw HIDPlusPlusError.tooManyParameters(parameters.count)
        }

        self.deviceIndex = deviceIndex
        self.featureIndex = featureIndex
        self.function = function
        self.softwareID = softwareID & 0x0F
        self.parameters = parameters
    }

    /// The value carried by a HID-over-GATT Report characteristic. The report
    /// ID is represented by its Report Reference descriptor, so it is omitted.
    var payload: Data {
        var bytes = [deviceIndex, featureIndex, (function << 4) | softwareID]
        bytes.append(contentsOf: parameters)
        bytes.append(contentsOf: repeatElement(0, count: Self.parameterLength - parameters.count))
        return Data(bytes)
    }

    /// The complete report used by APIs that expect the report ID in-band.
    var report: Data {
        Data([Self.reportID]) + payload
    }

    static func rootGetFeature(_ featureID: UInt16) throws -> HIDPlusPlusMessage {
        try HIDPlusPlusMessage(
            featureIndex: 0,
            function: 0,
            parameters: [UInt8(featureID >> 8), UInt8(featureID & 0xFF), 0]
        )
    }
}

enum LitraIllumination {
    static let featureID: UInt16 = 0x1990

    static func setPower(_ isOn: Bool, featureIndex: UInt8) throws -> HIDPlusPlusMessage {
        try HIDPlusPlusMessage(featureIndex: featureIndex, function: 1, parameters: [isOn ? 1 : 0])
    }

    static func setBrightness(_ lumens: UInt16, featureIndex: UInt8) throws -> HIDPlusPlusMessage {
        try HIDPlusPlusMessage(featureIndex: featureIndex, function: 4, parameters: bigEndianBytes(lumens))
    }

    static func setColorTemperature(_ kelvin: UInt16, featureIndex: UInt8) throws -> HIDPlusPlusMessage {
        try HIDPlusPlusMessage(featureIndex: featureIndex, function: 9, parameters: bigEndianBytes(kelvin))
    }

    private static func bigEndianBytes(_ value: UInt16) -> [UInt8] {
        [UInt8(value >> 8), UInt8(value & 0xFF)]
    }
}

