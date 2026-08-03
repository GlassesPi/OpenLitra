import XCTest
@testable import OpenLitra

final class HIDPlusPlusMessageTests: XCTestCase {
    func testRootFeatureQuery() throws {
        let message = try HIDPlusPlusMessage.rootGetFeature(0x1990)
        XCTAssertEqual(message.payload.count, 19)
        XCTAssertEqual(Array(message.payload.prefix(6)), [0xFF, 0x00, 0x0A, 0x19, 0x90, 0x00])
        XCTAssertEqual(message.report.first, 0x11)
        XCTAssertEqual(message.report.count, 20)
    }

    func testPowerMessage() throws {
        let message = try LitraIllumination.setPower(true, featureIndex: 0x0D)
        XCTAssertEqual(Array(message.payload.prefix(4)), [0xFF, 0x0D, 0x1A, 0x01])
    }

    func testBrightnessUsesBigEndianLumens() throws {
        let message = try LitraIllumination.setBrightness(400, featureIndex: 0x0D)
        XCTAssertEqual(Array(message.payload.prefix(5)), [0xFF, 0x0D, 0x4A, 0x01, 0x90])
    }

    func testTemperatureUsesBigEndianKelvin() throws {
        let message = try LitraIllumination.setColorTemperature(3_900, featureIndex: 0x0D)
        XCTAssertEqual(Array(message.payload.prefix(5)), [0xFF, 0x0D, 0x9A, 0x0F, 0x3C])
    }
}

