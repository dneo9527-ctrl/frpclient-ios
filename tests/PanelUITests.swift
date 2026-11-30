import XCTest
import UIKit

/// Run on the disposable acceptance simulator. The explicit launch argument
/// selects a DEBUG-only in-memory controller and an offline URLProtocol.
final class PanelUITests: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "com.doc.frpclient")

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testAppearanceChangesImmediatelyAndVersionsStayDistinct() throws {
        launch()
        app.tabBars.buttons["设置"].tap()
        let appearance = app.segmentedControls["frpc.appearance"]
        XCTAssertTrue(appearance.waitForExistence(timeout: 10), app.debugDescription)
        appearance.buttons["浅色"].tap()
        let light = app.screenshot()
        XCTAssertGreaterThan(backgroundLuminance(light), 0.6)
        attach(light, "01-light-settings")
        appearance.buttons["深色"].tap()
        let dark = app.screenshot()
        XCTAssertLessThan(backgroundLuminance(dark), 0.2)
        attach(dark, "02-dark-settings")
        // SwiftUI forwards the row identifier to both text leaves.
        let version = app.staticTexts.matching(NSPredicate(format:
            "identifier == %@ AND label == %@", "frpc.version.app", "1.3.0 (5)")).firstMatch
        let core = app.staticTexts.matching(NSPredicate(format:
            "identifier == %@ AND label == %@", "frpc.version.core", "0.72.0")).firstMatch
        reveal(version)
        XCTAssertTrue(version.isHittable, app.debugDescription)
        XCTAssertTrue(core.exists, app.debugDescription)
        attach(app.screenshot(), "03-dark-version-details")
        app.tabBars.buttons["连接"].tap()
        XCTAssertTrue(app.buttons["frpc.connect"].waitForExistence(timeout: 10))
        attach(app.screenshot(), "04-dark-connection")
    }

    func testNamesAndKeyboardDraftsStayInTheirOwnSlots() throws {
        launch()
        rename("Home relay")
        XCTAssertTrue(app.staticTexts["Home relay"].exists, app.debugDescription)
        let slots = app.segmentedControls["frpc.slots"]
        slots.buttons["配置 2"].tap()
        XCTAssertFalse(app.staticTexts["Home relay"].exists, app.debugDescription)
        rename("Second relay")
        slots.buttons["配置 1"].tap()
        XCTAssertTrue(app.staticTexts["Home relay"].exists, app.debugDescription)
        let address = app.textFields["服务器地址"]
        reveal(address)
        address.tap()
        address.typeText("draft.example.invalid")
        let done = app.buttons["frpc.keyboard.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), app.debugDescription)
        done.tap()
        XCTAssertEqual(address.value as? String, "draft.example.invalid")
        XCTAssertFalse(app.keyboards.firstMatch.exists, app.debugDescription)
        reveal(slots)
        slots.buttons["配置 2"].tap()
        XCTAssertTrue(app.staticTexts["Second relay"].exists, app.debugDescription)
        reveal(address)
        XCTAssertNotEqual(address.value as? String, "draft.example.invalid")
        reveal(slots)
        slots.buttons["配置 1"].tap()
        reveal(address)
        XCTAssertEqual(address.value as? String, "draft.example.invalid")
        attach(app.screenshot(), "05-saved-slot-draft")
    }

    func testLargeTypeRetainsReachableConnectionActions() throws {
        launch(extra: ["--frpc-ui-large-type"])
        let connect = app.buttons["frpc.connect"]
        reveal(connect)
        XCTAssertTrue(connect.isHittable, app.debugDescription)
        XCTAssertGreaterThanOrEqual(connect.frame.height, 44)
        XCTAssertGreaterThanOrEqual(connect.frame.minX, app.frame.minX)
        XCTAssertLessThanOrEqual(connect.frame.maxX, app.frame.maxX)
        XCTAssertGreaterThanOrEqual(connect.frame.width, app.frame.width * 0.65)
        XCTAssertLessThan(connect.frame.height, 160, "Primary action must not wrap into a vertical column")
        let test = app.buttons["frpc.test"]
        XCTAssertGreaterThanOrEqual(test.frame.minY, connect.frame.maxY)
        attach(app.screenshot(), "06-large-type-connection")
        app.tabBars.buttons["设置"].tap()
        let appearance = app.segmentedControls["frpc.appearance"]
        XCTAssertTrue(appearance.waitForExistence(timeout: 10), app.debugDescription)
        attach(app.screenshot(), "07-large-type-settings")
    }

    private func launch(extra: [String] = []) {
        app.launchArguments = ["--frpc-ui-fixture"] + extra
        app.launch()
        XCTAssertTrue(app.buttons["frpc.rename"].waitForExistence(timeout: 30), app.debugDescription)
    }

    private func rename(_ name: String) {
        let button = app.buttons["frpc.rename"]
        reveal(button)
        button.tap()
        let input = app.textFields["frpc.rename.name"]
        XCTAssertTrue(input.waitForExistence(timeout: 5), app.debugDescription)
        input.tap()
        input.typeText(name)
        app.buttons["frpc.rename.save"].tap()
        XCTAssertTrue(app.buttons["frpc.rename"].waitForExistence(timeout: 5), app.debugDescription)
    }

    private func reveal(_ element: XCUIElement) {
        if element.exists && element.isHittable { return }
        for _ in 0..<6 {
            app.swipeUp()
            if element.exists && element.isHittable { return }
        }
        for _ in 0..<6 {
            app.swipeDown()
            if element.exists && element.isHittable { return }
        }
        XCTFail("Element was not reachable: \(element)\n\(app.debugDescription)")
    }

    private func attach(_ screenshot: XCUIScreenshot, _ name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Sample the outer scroll-view gutter, away from text/cards. This checks
    /// actual rendered light/dark backgrounds, not merely the saved preference.
    private func backgroundLuminance(_ screenshot: XCUIScreenshot) -> Double {
        guard let image = screenshot.image.cgImage,
              let sample = image.cropping(to: CGRect(x: CGFloat(image.width) * 0.01,
                                                     y: CGFloat(image.height) * 0.20,
                                                     width: 4, height: 4)) else {
            XCTFail("Unable to sample screenshot"); return -1
        }
        var rgba = [UInt8](repeating: 0, count: 4)
        let result = rgba.withUnsafeMutableBytes { bytes -> Double in
            guard let context = CGContext(data: bytes.baseAddress, width: 1, height: 1,
                                          bitsPerComponent: 8, bytesPerRow: 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return -1 }
            context.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            let p = bytes.bindMemory(to: UInt8.self)
            return (Double(p[0]) * 0.2126 + Double(p[1]) * 0.7152 + Double(p[2]) * 0.0722) / 255
        }
        return result
    }
}
