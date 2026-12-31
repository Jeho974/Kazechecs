import XCTest

final class ParcoursTests: XCTestCase {
    @MainActor func testStockfishRepond() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["statut"].waitForExistence(timeout: 20))
        func toucher(_ c: String) { app.descendants(matching: .any)["case-\(c)"].firstMatch.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap() }
        toucher("e2"); toucher("e4")
        let coups = app.staticTexts["coups"]
        XCTAssertTrue(coups.waitForExistence(timeout: 10))
        let reponse = NSPredicate(format: "label MATCHES %@", "1\\. e4 .+")
        expectation(for: reponse, evaluatedWith: coups)
        waitForExpectations(timeout: 30)
        capturer("essai")
    }
    @MainActor func capturer(_ nom: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = nom; a.lifetime = .keepAlways
        add(a)
    }
}
