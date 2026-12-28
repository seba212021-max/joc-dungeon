import XCTest

/// Primele minute jucate cu atingeri adevărate pe ecran: titlu, tutorial, tabără, hartă, misiune, pauză, inventar.
@MainActor final class TouchTests: XCTestCase {
    private let app = XCUIApplication()
    override func setUp() { continueAfterFailure = false; XCUIDevice.shared.orientation = .landscapeLeft }

    private func point(_ x: Double, _ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)) }
    /// Butoanele de luptă, așezate față de colțul din dreapta jos la fel ca în joc (iPhone 17 Pro).
    private var attack: XCUICoordinate { point(app.frame.width - 108, app.frame.height - 67) }
    private var roll: XCUICoordinate { point(app.frame.width - 190, app.frame.height - 70) }
    private var prompt: XCUICoordinate { point(app.frame.width / 2, app.frame.height - 70) }
    /// Joystickul: degetul coboară în stânga, trage și ține.
    private func walk(_ dx: Double, _ dy: Double, _ hold: Double) {
        let a = point(170, app.frame.height - 130)
        a.press(forDuration: 0.05, thenDragTo: a.withOffset(CGVector(dx: dx * 60, dy: dy * 60)), withVelocity: .fast, thenHoldForDuration: hold)
    }
    private func tap(_ name: String, _ limit: Double = 20) {
        let b = app.buttons[name].firstMatch; XCTAssert(b.waitForExistence(timeout: limit), "lipsește butonul \(name)"); b.tap()
    }
    private func text(_ part: String) -> XCUIElement { app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch }
    private func snap(_ n: String) { let a = XCTAttachment(screenshot: app.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }

    func testFirstMinutesByTouch() {
        app.launch()
        tap("Începe", 60)
        XCTAssert(text("Trage de joystick").waitForExistence(timeout: 60), "tutorialul nu a pornit"); snap("1-tutorial")
        for _ in 0..<12 where text("Trage de joystick").exists { walk(0.7, 0.7, 1) }
        XCTAssert(text("a treia lovitură").waitForExistence(timeout: 10), "joystickul nu mișcă eroul"); snap("2-arma")
        for k in 0..<20 where !text("ROSTOGOLIRE").exists { attack.press(forDuration: 1.5); if k % 4 == 3 { walk(0.7, 0.7, 0.4) } }
        XCTAssert(text("ROSTOGOLIRE").waitForExistence(timeout: 10), "atacul nu învinge dușmanii din tutorial"); roll.tap(); snap("3-rostogolire")
        tap("Pauză"); tap("Sari peste tutorial")

        // tabăra: până la masa cu harta, apoi butonul care apare lângă ea
        XCTAssert(app.buttons["Setări"].firstMatch.waitForExistence(timeout: 60), "tabăra nu s-a deschis"); sleep(1)
        let map = text("Harta adâncurilor")
        for _ in 0..<8 where !map.exists { walk(-0.86, -0.51, 0.25); prompt.tap(); _ = map.waitForExistence(timeout: 1.5) }
        XCTAssert(map.exists, "harta nu s-a deschis"); snap("4-harta")
        tap("Coboară")
        XCTAssert(app.buttons["Pauză"].firstMatch.waitForExistence(timeout: 90), "misiunea nu a pornit"); sleep(3)
        walk(1, 0, 1); attack.press(forDuration: 1); roll.tap(); snap("5-misiune")
        tap("Pauză"); snap("6-pauza"); tap("Continuă"); sleep(1)
        tap("Inventar"); XCTAssert(app.buttons["Închide"].firstMatch.waitForExistence(timeout: 10), "inventarul nu s-a deschis"); snap("7-inventar"); tap("Închide")
        tap("Pauză"); tap("Înapoi în tabără"); tap("Sigur? Prada rămâne la tine"); tap("În tabără", 30)
        XCTAssert(app.buttons["Setări"].firstMatch.waitForExistence(timeout: 60), "nu s-a întors în tabără")
        tap("Setări"); tap("Închide"); snap("8-tabara")
    }
}
