// KairosUITests.swift
// KairosUITests

import XCTest

final class KairosUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunches() throws {
        let app = XCUIApplication()
        app.launch()
    }
}
