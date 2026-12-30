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
        tap("Start", 60)
        XCTAssert(text("Drag the joystick").waitForExistence(timeout: 60), "tutorialul nu a pornit"); snap("1-tutorial")
        for _ in 0..<12 where text("Drag the joystick").exists { walk(0.7, 0.7, 1) }
        XCTAssert(text("the third hit").waitForExistence(timeout: 10), "joystickul nu mișcă eroul"); snap("2-arma")
        for k in 0..<20 where !text("ROLL").exists { attack.press(forDuration: 1.5); if k % 4 == 3 { walk(0.7, 0.7, 0.4) } }
        XCTAssert(text("ROLL").waitForExistence(timeout: 10), "atacul nu învinge dușmanii din tutorial"); roll.tap(); snap("3-rostogolire")
        tap("Pause"); tap("Skip the tutorial")

        // tabăra: până la masa cu harta, apoi butonul care apare lângă ea
        XCTAssert(app.buttons["Settings"].firstMatch.waitForExistence(timeout: 60), "tabăra nu s-a deschis"); sleep(1)
        let map = text("Map of the Depths")
        for _ in 0..<8 where !map.exists { walk(-0.86, -0.51, 0.25); prompt.tap(); _ = map.waitForExistence(timeout: 1.5) }
        XCTAssert(map.exists, "harta nu s-a deschis"); snap("4-harta")
        tap("Descend")
        XCTAssert(app.buttons["Pause"].firstMatch.waitForExistence(timeout: 90), "misiunea nu a pornit"); sleep(3)
        walk(1, 0, 1); attack.press(forDuration: 1); roll.tap(); snap("5-misiune")
        tap("Pause"); if !app.buttons["Continue"].firstMatch.waitForExistence(timeout: 20) { tap("Pause") } // pe o mașină foarte lentă atingerea se poate pierde
        snap("6-pauza"); tap("Continue"); sleep(1)
        tap("Inventory"); XCTAssert(app.buttons["Close"].firstMatch.waitForExistence(timeout: 10), "inventarul nu s-a deschis"); snap("7-inventar"); tap("Close")
        tap("Pause"); tap("Back to camp"); tap("Sure? You keep your loot"); tap("To camp", 30)
        XCTAssert(app.buttons["Settings"].firstMatch.waitForExistence(timeout: 60), "nu s-a întors în tabără")
        tap("Settings"); tap("Close"); snap("8-tabara")
    }

    /// Ceasul de probă: tutorialul adevărat, dus până la capăt cu degetul, apoi o luptă, coroana și pauza.
    func testWatchByTouch() {
        app.launch()
        tap("Settings", 60); tap("Test the watch version")
        let w = app.otherElements["ceas"].firstMatch; XCTAssert(w.waitForExistence(timeout: 30), "ceasul de probă nu s-a deschis")
        func at(_ x: Double, _ y: Double) -> XCUICoordinate { w.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        func pull(_ dx: Double, _ dy: Double, _ hold: Double) { let a = at(0.5, 0.6); a.press(forDuration: 0.12, thenDragTo: a.withOffset(CGVector(dx: dx * 40, dy: dy * 40)), withVelocity: .slow, thenHoldForDuration: hold) }
        func flick() { let a = at(0.4, 0.6); a.press(forDuration: 0, thenDragTo: at(0.75, 0.55), withVelocity: .fast, thenHoldForDuration: 0) }
        XCTAssert(text("Hold and drag").waitForExistence(timeout: 60), "tutorialul de ceas nu a pornit"); snap("ceas-1-mers")
        // spre lumini, după direcția spusă de VoiceOver
        let ways = ["right", "upper right", "up", "upper left", "left", "lower left", "down", "lower right"]
        for k in 0..<40 where text("Hold and drag").exists {
            let v = app.descendants(matching: .any).matching(NSPredicate(format: "value BEGINSWITH 'Light direction: '")).firstMatch
            guard v.exists, let s = v.value as? String, let n = ways.firstIndex(of: String(s.dropFirst(17))) else { sleep(1); continue }
            let a = Double(n) * .pi / 4; pull(cos(a), -sin(a), 0.25); if k == 1 { snap("ceas-1-dupa-mers") }
        }
        // degetul ridicat după ultima lumină poate încheia singur lecția a doua, deci e bună și a treia
        // fiecare întrebare despre ecran oprește jocul cam o jumătate de secundă, deci se întreabă rar
        for _ in 0..<40 where !text("Lift your finger").exists && !text("Swipe").exists { sleep(2) }
        XCTAssert(text("Lift your finger").exists || text("Swipe").exists, "tragerea nu duce eroul la lumini"); snap("ceas-2-atac")
        for _ in 0..<12 where text("Lift your finger").exists { pull(0.5, 0.2, 0.2); sleep(3) }
        for _ in 0..<20 where !text("Swipe").exists { sleep(2) }
        XCTAssert(text("Swipe").exists, "eroul nu atacă singur"); snap("ceas-3-rostogolire")
        for _ in 0..<20 where text("Swipe").exists { flick(); sleep(2) }
        for _ in 0..<20 where !text("Tap to").exists { sleep(2) }
        XCTAssert(text("Tap to").exists, "glisarea nu rostogolește"); snap("ceas-4-relicva")
        for _ in 0..<10 where text("Tap to").exists { at(0.6, 0.6).tap(); sleep(2) }
        XCTAssertFalse(text("Tap to").exists, "atingerea nu folosește relicva"); sleep(3); snap("ceas-5-lupta")
        // lupta finală, apoi meniul se deschide singur
        let fight = app.buttons["Fight"].firstMatch
        // atinge acolo unde meniul nu are niciun buton: deschis între timp, ar porni singur o arenă
        for k in 0..<60 where !fight.exists { if k % 3 == 2 { at(0.5, 0.4).tap() }; sleep(2) }
        if !fight.exists { snap("ceas-5-ramas") }
        XCTAssert(fight.exists, "tutorialul de ceas nu s-a terminat"); snap("ceas-6-meniu"); fight.tap(); sleep(4)
        // pauza întâi: prima arenă are doar cinci dușmani și se poate termina cât proba caută butoane
        let out = app.buttons["Leave with loot"].firstMatch, menu = app.buttons["Menu"].firstMatch
        at(0.1, 0.09).tap(); XCTAssert(out.waitForExistence(timeout: 20), "pauza nu s-a deschis")
        tap("Continue"); at(0.1, 0.09).tap(); XCTAssert(out.waitForExistence(timeout: 20), "pauza nu merge imediat după revenire")
        tap("Continue"); sleep(3); pull(0.7, 0.4, 0.5); flick(); at(0.6, 0.6).tap(); snap("ceas-7-arena")
        if !menu.exists { at(0.1, 0.09).tap() }
        for _ in 0..<10 where !out.exists && !menu.exists { sleep(1) }
        if out.exists { out.tap() }
        XCTAssert(menu.waitForExistence(timeout: 20), "lupta nu s-a încheiat"); snap("ceas-8-rezultat")
        tap("Menu"); tap("Close the watch"); XCTAssert(app.buttons["Settings"].firstMatch.waitForExistence(timeout: 20) || app.buttons["Close"].firstMatch.exists, "telefonul nu a revenit")
    }
}
