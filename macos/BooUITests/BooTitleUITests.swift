//
//  BooTitleUITests.swift
//  BooUITests
//
//  Created by luca on 13.10.2025.
//

import XCTest

final class BooTitleUITests: BooCustomConfigCase {
    override func setUp() async throws {
        try await super.setUp()
        try updateConfig(#"title = "BooUITestsLaunchTests""#)
    }

    @MainActor
    func testTitle() throws {
        let app = try booApplication()
        app.launch()

        XCTAssertEqual(app.windows.firstMatch.title, "BooUITestsLaunchTests", "Oops, `title=` doesn't work!")
    }
}
