import XCTest

/// Parcours complets, moteurs réels compris. Progression vierge à chaque lancement.
final class ParcoursTests: XCTestCase {
    @MainActor private func lancer(_ options: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-essais"] + options
        app.launchEnvironment["EXEMPLE"] = Bundle(for: Self.self).path(forResource: "exemple", ofType: "json") ?? ""
        app.launch()
        XCTAssertTrue(app.buttons["Jouer"].firstMatch.waitForExistence(timeout: 30))
        return app
    }
    @MainActor private func capturer(_ nom: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = nom; a.lifetime = .keepAlways
        add(a)
    }
    /// Fait défiler jusqu'à l'élément puis le touche.
    @MainActor private func toucher(_ e: XCUIElement, _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<8 where !(e.exists && e.isHittable) { if e.waitForExistence(timeout: 1), e.isHittable { break }; app.swipeUp(velocity: .slow) }
        XCTAssertTrue(e.waitForExistence(timeout: 5), "\(e)", file: file, line: line)
        e.tap()
    }
    @MainActor private func jouer(_ d: String, _ a: String, _ app: XCUIApplication) {
        for c in [d, a] { app.descendants(matching: .any)["case-\(c)"].firstMatch.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap() }
    }
    @MainActor private func attendre(_ e: XCUIElement, _ texte: String, _ t: TimeInterval = 40) {
        expectation(for: NSPredicate(format: "label CONTAINS %@", texte), evaluatedWith: e)
        waitForExpectations(timeout: t)
    }

    /// L'échiquier occupe presque toute la largeur de l'écran.
    @MainActor private func verifierLargeur(_ app: XCUIApplication, line: UInt = #line) {
        let c = app.descendants(matching: .any)["case-a1"].firstMatch.frame.width
        XCTAssertGreaterThan(c * 8, app.frame.width * 0.95, "échiquier trop petit", line: line)
    }
    /// Luminosité moyenne de l'écran, de 0 (noir) à 1 (blanc).
    @MainActor private func luminosite() -> CGFloat {
        guard let i = XCUIScreen.main.screenshot().image.cgImage else { return .nan }
        var p = [UInt8](repeating: 0, count: 4)
        let c = CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        c?.interpolationQuality = .medium
        c?.draw(i, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (CGFloat(p[0]) + CGFloat(p[1]) + CGFloat(p[2])) / 765
    }

    @MainActor func testPartieContreMaia() {
        let app = lancer()
        capturer("01-accueil")
        app.tabBars.buttons["Jouer"].tap()
        capturer("02-jouer")
        toucher(app.buttons["adversaire-maeva"], app)
        let blancs = app.buttons["Blancs"]
        toucher(blancs, app)
        sleep(1)
        capturer("03-configuration")
        toucher(app.buttons["commencer"], app)
        attendre(app.staticTexts["statut"], "À toi")
        jouer("e2", "e4", app)
        // Le coach contrôle le coup, puis Maia répond.
        attendre(app.staticTexts["statut"], "À toi", 60)
        XCTAssertGreaterThanOrEqual(app.scrollViews["ruban"].buttons.count, 2)
        app.buttons["Indice"].tap()
        sleep(3)
        verifierLargeur(app)
        capturer("04-partie-coach")
        app.buttons["options-partie"].tap()
        capturer("25-options-partie")
        app.buttons["Voir les menaces"].tap()
        sleep(1)
        capturer("26-menaces")
        app.buttons["options-partie"].tap()
        app.buttons["Mode concentration"].tap()
        sleep(1)
        capturer("27-concentration")
        app.buttons["options-partie"].tap()
        app.buttons["Quitter la concentration"].tap()
        XCTAssertTrue(app.navigationBars.buttons.firstMatch.waitForExistence(timeout: 5))
        // Interruption puis reprise.
        app.navigationBars.buttons.firstMatch.tap()
        toucher(app.buttons["Reprendre la partie"], app)
        attendre(app.staticTexts["statut"], "À toi")
        XCTAssertGreaterThanOrEqual(app.scrollViews["ruban"].buttons.count, 2)
    }

    @MainActor func testMatADeuxPuisBilan() {
        let app = lancer()
        app.tabBars.buttons["Jouer"].tap()
        toucher(app.buttons["jouer-deux"], app)
        toucher(app.buttons["commencer"], app)
        for (d, a) in [("e2", "e4"), ("e7", "e5"), ("d1", "h5"), ("b8", "c6"), ("f1", "c4"), ("g8", "f6"), ("h5", "f7")] { jouer(d, a, app); usleep(400_000) }
        XCTAssertTrue(app.staticTexts["resultat"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["resultat"].label, "Les Blancs gagnent")
        sleep(4)
        verifierLargeur(app)
        capturer("05-fin")
        XCTAssertTrue(app.buttons["Analyser la partie"].isHittable, "bouton du bilan caché")
        app.buttons["Analyser la partie"].tap()
        toucher(app.buttons["analyser"], app)
        XCTAssertTrue(app.staticTexts["Le fil de la partie"].waitForExistence(timeout: 120))
        capturer("06-bilan")
        app.scrollViews["ruban"].buttons.element(boundBy: 5).tap()
        XCTAssertTrue(app.buttons["Rejoue ce moment"].waitForExistence(timeout: 10))
        capturer("07-gaffe")
    }

    @MainActor func testLecon() {
        let app = lancer()
        app.tabBars.buttons["Apprendre"].tap()
        capturer("08-apprendre")
        app.buttons["lecon-suivante"].tap()
        sleep(1)
        capturer("09-lecon")
        toucher(app.buttons["continuer"], app)
        capturer("10-demonstration")
        toucher(app.buttons["continuer"], app)
        for i in 0..<12 {
            guard app.staticTexts["consigne"].waitForExistence(timeout: 5) else { break }
            if i == 0 { capturer("11-exercice") }
            toucher(app.buttons["reponse"], app)
            let s = app.buttons["suivant"]
            XCTAssertTrue(s.waitForExistence(timeout: 20))
            toucher(s, app)
        }
        XCTAssertTrue(app.staticTexts["Leçon terminée"].waitForExistence(timeout: 10))
        capturer("12-lecon-finie")
        // Test de validation : tout passer ne valide rien, et la leçon reviendra.
        toucher(app.buttons["valider-lecon"], app)
        for i in 0..<3 {
            XCTAssertTrue(app.staticTexts["consigne"].waitForExistence(timeout: 5))
            if i == 0 { capturer("80-test-lecon") }
            toucher(app.buttons["reponse"], app)
            XCTAssertTrue(app.buttons["suivant"].waitForExistence(timeout: 20))
            toucher(app.buttons["suivant"], app)
        }
        attendre(app.staticTexts["resultat-test"], "Encore un effort", 10)
        capturer("81-test-lecon-resultat")
    }

    @MainActor func testOuverturesFinalesCelebres() {
        let app = lancer(["-exemple"])
        app.tabBars.buttons["Apprendre"].tap()
        toucher(app.buttons["acces-ouvertures"], app)
        toucher(app.buttons["ouverture-italienne"], app)
        toucher(app.buttons["arbre"], app)
        for c in ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4"] { toucher(app.buttons["suite-\(c)"], app) }
        // Après 3. Fc4, l'Italienne propose plusieurs suites.
        XCTAssertGreaterThan(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'suite-'")).count, 1)
        verifierLargeur(app)
        capturer("82-arbre")
        app.buttons["arbre-retour"].tap()
        XCTAssertTrue(app.buttons["suite-f1c4"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        capturer("83-ouverture")
        // Glisser sur l'échiquier ne fait pas défiler la fiche.
        let bas = app.windows.firstMatch
        bas.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.95)).press(forDuration: 0.05, thenDragTo: bas.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.6)))
        sleep(1)
        capturer("84-ouverture-fiche")
        toucher(app.buttons["varie"], app)
        sleep(1)
        jouer("e2", "e4", app)
        sleep(1)
        capturer("85-entrainement-varie")
        while !app.tabBars.buttons["Apprendre"].exists, app.navigationBars.buttons.firstMatch.exists { app.navigationBars.buttons.firstMatch.tap(); sleep(1) }
        app.navigationBars.buttons.firstMatch.tap()
        toucher(app.buttons["acces-finales"], app)
        sleep(1)
        capturer("86-finales")
        toucher(app.buttons["finale-lucena"], app)
        app.buttons["indice-finale"].tap()
        XCTAssertTrue(app.staticTexts["Regarde la pièce entourée."].waitForExistence(timeout: 20))
        capturer("87-finale-indice")
        toucher(app.buttons["autre-couleur"], app)
        sleep(1)
        capturer("88-finale-variee")
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        toucher(app.buttons["acces-celebres"], app)
        toucher(app.buttons["celebre-opera"], app)
        toucher(app.buttons["trouve-le-coup"], app)
        XCTAssertTrue(app.buttons["Montrer le coup"].waitForExistence(timeout: 10))
        sleep(2)
        app.buttons["Montrer le coup"].tap()
        sleep(1)
        capturer("89-trouve-le-coup")
        jouer("d1", "d8", app)
        XCTAssertTrue(app.buttons["suivant"].waitForExistence(timeout: 5))
        app.buttons["suivant"].tap()
        attendre(app.staticTexts["bilan-trouver"], "0 sur 1", 10)
    }

    /// Grand écran : l'échiquier est à gauche en paysage, au-dessus en portrait.
    @MainActor func testIPad() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "réservé à l'iPad")
        let app = lancer(["-exemple"])
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        sleep(2)
        capturer("101-ipad-accueil")
        // Selon la largeur, iOS montre une barre latérale (cellules) ou une barre d'onglets (boutons).
        func onglet(_ nom: String, puis attendu: XCUIElement) {
            let l = app.cells.matching(NSPredicate(format: "label == %@", nom)).firstMatch, debut = Date()
            (l.waitForExistence(timeout: 5) ? l : app.buttons[nom].firstMatch).tap()
            XCTAssertTrue(attendu.waitForExistence(timeout: 60), nom)
            print("MESURE iPad, \(nom) : \(Date().timeIntervalSince(debut)) s")
        }
        let case1 = app.descendants(matching: .any)["case-a1"].firstMatch
        onglet("Analyse", puis: app.buttons["analyse-libre"])
        onglet("Accueil", puis: app.buttons["seance"])
        onglet("Analyse", puis: app.buttons["analyse-libre"])
        toucher(app.buttons["analyse-libre"], app)
        // Une requête envoyée pendant la transition peut rester bloquée 30 s dans l'outil de test. Les gels de l'app sont mesurés par FluiditeTests.
        sleep(6)
        XCTAssertTrue(case1.waitForExistence(timeout: 60))
        sleep(4)
        capturer("102-ipad-analyse-paysage")
        func echiquier() -> CGRect { ["a1", "h8"].map { app.descendants(matching: .any)["case-\($0)"].firstMatch.frame }.reduce(.null) { $0.union($1) } }
        var e = echiquier(), f = app.windows.firstMatch.frame
        XCTAssertGreaterThan(f.width, f.height)
        // Le panneau garde au moins 250 points à droite de l'échiquier, que la barre latérale soit ouverte ou non.
        XCTAssertGreaterThan(f.maxX - e.maxX, 250); XCTAssertGreaterThan(e.height, f.height * 0.5)
        XCUIDevice.shared.orientation = .portrait
        for _ in 0..<30 { sleep(1); let w = app.windows.firstMatch.frame; if w.width < w.height { break } }
        sleep(3)
        capturer("103-ipad-analyse-portrait")
        e = echiquier(); f = app.windows.firstMatch.frame
        XCTAssertEqual(e.midX, f.midX, accuracy: 30); XCTAssertGreaterThan(e.width, f.width * 0.6)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["mon-coach"].waitForExistence(timeout: 30))
        toucher(app.buttons["mon-coach"], app)
        XCTAssertTrue(app.buttons["question"].firstMatch.waitForExistence(timeout: 30))
        app.buttons["question"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts.matching(identifier: "reponse-coach").firstMatch.waitForExistence(timeout: 90))
        XCUIDevice.shared.orientation = .landscapeLeft
        for _ in 0..<30 { sleep(1); let w = app.windows.firstMatch.frame; if w.width > w.height { break } }
        sleep(3)
        capturer("104-ipad-coach-paysage")
    }

    @MainActor func testMonCoach() {
        let app = lancer(["-exemple"])
        app.tabBars.buttons["Analyse"].tap()
        toucher(app.buttons["mon-coach"], app)
        XCTAssertTrue(app.textFields["champ-coach"].waitForExistence(timeout: 10))
        capturer("110-coach")
        app.buttons["question"].firstMatch.tap()
        let r = app.staticTexts.matching(identifier: "reponse-coach")
        XCTAssertTrue(r.firstMatch.waitForExistence(timeout: 60))
        capturer("111-coach-reponse")
        // Une question écrite : le coach reconnaît le coup et le vérifie avec Stockfish.
        app.textFields["champ-coach"].tap()
        app.textFields["champ-coach"].typeText("Que vaut e4 ?")
        capturer("112-coach-clavier")
        app.buttons["envoyer-coach"].tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: r); waitForExpectations(timeout: 60)
        XCTAssertTrue(r.element(boundBy: 1).label.hasPrefix("e4 est"), r.element(boundBy: 1).label)
        app.buttons.matching(identifier: "detail-coach").element(boundBy: app.buttons.matching(identifier: "detail-coach").count - 1).tap()
        app.buttons.matching(identifier: "montre-coach").element(boundBy: app.buttons.matching(identifier: "montre-coach").count - 1).tap()
        XCTAssertTrue(app.buttons["revenir-coach"].waitForExistence(timeout: 5))
        capturer("113-coach-montre")
        app.buttons["revenir-coach"].tap()
    }

    @MainActor func testRappels() {
        let app = lancer(["-exemple"])
        app.buttons["reglages"].tap()
        toucher(app.buttons["rappels"], app)
        XCTAssertTrue(app.switches["rappel-entrainement"].waitForExistence(timeout: 5))
        capturer("100-rappels")
    }

    @MainActor func testStatistiquesEtRapport() {
        let app = lancer(["-exemple"])
        app.buttons["progres"].tap()
        toucher(app.buttons["statistiques"], app)
        XCTAssertTrue(app.staticTexts["Résultats"].waitForExistence(timeout: 20))
        capturer("90-statistiques")
        for i in 1...4 { app.swipeUp(); sleep(1); capturer("9\(i)-statistiques") }
        app.navigationBars.buttons.firstMatch.tap()
        toucher(app.buttons["rapport"], app)
        XCTAssertTrue(app.staticTexts["Ta semaine"].waitForExistence(timeout: 20))
        capturer("95-rapport")
        app.swipeUp(); sleep(1)
        capturer("96-rapport")
        app.swipeUp(); sleep(1)
        capturer("97-rapport")
    }

    @MainActor func testPuzzles() {
        let app = lancer()
        app.tabBars.buttons["Puzzles"].tap()
        capturer("13-puzzles")
        app.buttons["puzzles-adaptatif"].tap()
        XCTAssertTrue(app.buttons["solution"].waitForExistence(timeout: 20))
        sleep(1)
        verifierLargeur(app)
        capturer("14-puzzle")
        app.buttons["solution"].tap()
        XCTAssertTrue(app.buttons["suivant"].waitForExistence(timeout: 30))
        capturer("15-puzzle-solution")
        toucher(app.buttons["suivant"], app)
        XCTAssertTrue(app.buttons["solution"].waitForExistence(timeout: 20))
    }

    @MainActor func testAnalyseEtImport() {
        let app = lancer()
        app.tabBars.buttons["Analyse"].tap()
        capturer("16-analyse")
        app.buttons["analyse-libre"].tap()
        XCTAssertTrue(app.staticTexts["Stockfish 19"].waitForExistence(timeout: 30))
        jouer("e2", "e4", app)
        sleep(4)
        verifierLargeur(app)
        capturer("17-analyse-libre")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Profondeur'")).firstMatch.exists)
    }

    /// Écrans d'un joueur régulier, avec une progression inventée.
    @MainActor func testProgressionRemplie() {
        let app = lancer(["-exemple"])
        XCTAssertTrue(app.buttons["Importer"].waitForExistence(timeout: 10))
        capturer("30-accueil-rempli")
        app.swipeUp()
        sleep(1)
        capturer("31-accueil-rempli-bas")
        app.buttons["progres"].tap()
        XCTAssertTrue(app.staticTexts["Badges"].waitForExistence(timeout: 10))
        capturer("32-progres-rempli")
        app.swipeUp()
        sleep(1)
        capturer("33-progres-rempli-bas")
        app.buttons["Fermer"].tap()
        app.tabBars.buttons["Analyse"].tap()
        sleep(1)
        capturer("34-analyse-remplie")
        app.tabBars.buttons["Apprendre"].tap()
        sleep(1)
        capturer("35-apprendre-rempli")
    }

    /// Coach personnalisé : profil, erreurs récurrentes, « Mes erreurs » et explications, sur des parties réellement analysées.
    @MainActor func testCoachPersonnalise() {
        let app = lancer(["-exemple"])
        app.tabBars.buttons["Apprendre"].tap()
        toucher(app.buttons["profil"], app)
        XCTAssertTrue(app.staticTexts["Par priorité de travail"].waitForExistence(timeout: 20))
        capturer("60-profil")
        app.swipeUp(); sleep(1)
        capturer("61-profil-suite")
        app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast)
        toucher(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'competence-'")).firstMatch, app)
        XCTAssertTrue(app.staticTexts["Sur quoi il repose"].waitForExistence(timeout: 10))
        capturer("62-competence")
        app.navigationBars.buttons.firstMatch.tap()
        toucher(app.buttons["habitudes"], app)
        XCTAssertTrue(app.staticTexts["Ce qui revient"].waitForExistence(timeout: 10), "aucune habitude récurrente")
        capturer("63-habitudes")
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'habitude-'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Pour progresser"].waitForExistence(timeout: 10))
        capturer("64-faiblesse")
        app.tabBars.buttons["Puzzles"].tap()
        toucher(app.buttons["mes-erreurs"], app)
        XCTAssertTrue(app.buttons["rejouer-erreurs"].waitForExistence(timeout: 10))
        capturer("65-mes-erreurs")
        app.buttons["rejouer-erreurs"].tap()
        XCTAssertTrue(app.buttons["solution"].waitForExistence(timeout: 20))
        verifierLargeur(app)
        capturer("66-erreur")
        app.buttons["solution"].tap()
        XCTAssertTrue(app.buttons["suivant"].waitForExistence(timeout: 10))
        toucher(app.buttons["coach-meilleur"], app)
        sleep(1)
        capturer("67-coach")
        app.buttons["Complet"].firstMatch.tap()
        sleep(1)
        capturer("68-coach-complet")
    }

    @MainActor func testPlacement() {
        let app = lancer()
        app.tabBars.buttons["Apprendre"].tap()
        toucher(app.buttons["placement"], app)
        capturer("70-test-intro")
        app.buttons["commencer-test"].tap()
        XCTAssertTrue(app.staticTexts["Ton expérience"].waitForExistence(timeout: 5))
        capturer("71-test-questions")
        toucher(app.buttons["passer-exercices"], app)
        for i in 0..<25 {
            guard app.staticTexts["consigne"].waitForExistence(timeout: 15) else { break }
            if i == 0 { capturer("72-test-exercice") }
            toucher(app.buttons["reponse"], app)
            let s = app.buttons["suivant"]
            XCTAssertTrue(s.waitForExistence(timeout: 30))
            toucher(s, app)
            if app.buttons["finir-test"].waitForExistence(timeout: 2) { break }
        }
        XCTAssertTrue(app.staticTexts["resultat-test"].waitForExistence(timeout: 10))
        capturer("73-test-resultat")
        // Tout passé : le test situe le joueur au premier niveau, sans rien inventer.
        XCTAssertTrue(app.staticTexts["resultat-test"].label.contains("Découverte"), app.staticTexts["resultat-test"].label)
        toucher(app.buttons["finir-test"], app)
    }

    @MainActor func testImportEtSauvegarde() {
        let app = lancer()
        app.tabBars.buttons["Analyse"].tap()
        toucher(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Importer'")).firstMatch, app)
        let t = app.textViews["texte-import"]
        XCTAssertTrue(t.waitForExistence(timeout: 10))
        t.tap(); t.typeText("1. e4 e5 2. Ke8")
        app.buttons["ouvrir-import"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["message-import"].firstMatch.waitForExistence(timeout: 10))
        capturer("23-import")
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons["Accueil"].tap()
        toucher(app.buttons["reglages"], app)
        toucher(app.buttons["Sauvegarde"], app)
        XCTAssertTrue(app.buttons["Exporter ma progression"].waitForExistence(timeout: 10))
        capturer("24-sauvegarde")
        app.navigationBars.buttons.firstMatch.tap()
        toucher(app.descendants(matching: .any)["confidentialite"].firstMatch, app)
        sleep(1)
        capturer("28-confidentialite")
    }

    @MainActor func testReglagesMoteursSeance() {
        let app = lancer()
        app.buttons["progres"].tap()
        XCTAssertTrue(app.staticTexts["Badges"].waitForExistence(timeout: 10))
        capturer("18-progres")
        app.buttons["Fermer"].tap()
        app.buttons["reglages"].tap()
        sleep(1)
        capturer("19-reglages")
        toucher(app.descendants(matching: .any)["moteurs"].firstMatch, app)
        app.buttons["vitesse"].tap()
        XCTAssertTrue(app.staticTexts["mesure"].waitForExistence(timeout: 30))
        attendre(app.staticTexts["mesure"], "nœuds par seconde")
        capturer("20-moteurs")
        let l = app.descendants(matching: .any)["lancement"].firstMatch
        if l.exists { print("MESURE lancement : \(l.label) \(l.value ?? "")") }
        app.navigationBars.buttons.firstMatch.tap()
        toucher(app.descendants(matching: .any)["licences"].firstMatch, app)
        XCTAssertTrue(app.staticTexts["Stockfish 19"].waitForExistence(timeout: 10))
        capturer("21-licences")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Fermer"].tap()
        toucher(app.buttons["seance"], app)
        XCTAssertTrue(app.buttons["quitter-seance"].waitForExistence(timeout: 10))
        capturer("22-seance")
    }

    /// Thème sombre et très grand texte : captures de contrôle, et audit d'accessibilité d'Apple bloquant sur chaque onglet.
    @MainActor func testSombreGrandTexteEtAudit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-essais", "-apparence", "sombre", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launch()
        continueAfterFailure = true
        for (i, o) in ["Accueil", "Jouer", "Apprendre", "Puzzles", "Analyse"].enumerated() {
            XCTAssertTrue(app.tabBars.buttons[o].waitForExistence(timeout: 30))
            app.tabBars.buttons[o].tap()
            sleep(1)
            XCTAssertLessThan(luminosite(), 0.4, "\(o) n'est pas en thème sombre")
            capturer("3\(i)-sombre-\(o.lowercased())")
            try app.performAccessibilityAudit(for: [.sufficientElementDescription, .contrast, .textClipped, .hitRegion]) { p in
                // Contenu qui passe sous la barre d'onglets translucide : le contraste mesuré est celui du mélange.
                if p.auditType == .contrast, let e = p.element, e.frame.maxY > app.tabBars.firstMatch.frame.minY - 60 { return true }
                XCTFail("\(o) : \(p.compactDescription) — \(p.element?.label ?? "élément inconnu") \(p.element.map { "\($0.frame)" } ?? "")")
                return true
            }
        }
        // Écran de jeu : échiquier entier et commandes visibles malgré le très grand texte.
        app.tabBars.buttons["Jouer"].tap()
        toucher(app.buttons["jouer-deux"], app)
        toucher(app.buttons["commencer"], app)
        jouer("e2", "e4", app)
        for c in ["case-a1", "case-h8"] { XCTAssertTrue(app.frame.contains(app.descendants(matching: .any)[c].firstMatch.frame), c) }
        XCTAssertTrue(app.buttons["Retourner"].isHittable)
        capturer("35-sombre-partie")
    }

    /// Par défaut, l'app suit le thème de l'iPhone. La CI joue ce test deux fois, simulateur clair puis sombre :
    /// `XCUIDevice.appearance` est sans effet sous `xcodebuild` avec iOS 26.
    @MainActor func testSuitLeThemeDuSysteme() {
        let sombre = ProcessInfo.processInfo.environment["THEME_SYSTEME"] == "sombre"
        _ = lancer()
        sleep(1)
        capturer(sombre ? "36-systeme-sombre" : "36-systeme-clair")
        if sombre { XCTAssertLessThan(luminosite(), 0.4) } else { XCTAssertGreaterThan(luminosite(), 0.6) }
    }

    /// Écrans les plus chargés : rien d'essentiel ne doit sortir de l'écran. Rejoué sur un petit iPhone par la CI.
    @MainActor func testEcransCharges() {
        let p = ProcessInfo.processInfo.environment["PREFIXE_CAPTURES"] ?? "40"
        let app = lancer(["-exemple"])
        capturer("\(p)a-accueil")
        for (n, o) in ["Jouer", "Apprendre", "Puzzles", "Analyse"].enumerated() { app.tabBars.buttons[o].tap(); usleep(700_000); capturer("\(p)\(["b", "c", "d", "e"][n])-\(o.lowercased())") }
        toucher(app.buttons["mon-coach"], app)
        XCTAssertTrue(app.buttons["question"].firstMatch.waitForExistence(timeout: 10))
        app.buttons["question"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts.matching(identifier: "reponse-coach").firstMatch.waitForExistence(timeout: 60))
        capturer("\(p)h-coach")
        app.textFields["champ-coach"].tap()
        app.textFields["champ-coach"].typeText("Que vaut e4 ?")
        XCTAssertTrue(app.buttons["envoyer-coach"].isHittable, "envoi caché par le clavier")
        capturer("\(p)i-coach-clavier")
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons["Jouer"].tap()
        toucher(app.buttons["adversaire-maeva"], app)
        toucher(app.buttons["Blancs"], app)
        XCTAssertTrue(app.buttons["commencer"].isHittable)
        toucher(app.buttons["5 + 0"], app)
        app.buttons["commencer"].tap()
        attendre(app.staticTexts["statut"], "À toi")
        jouer("e2", "e4", app)
        attendre(app.staticTexts["statut"], "À toi", 60)
        app.buttons["Indice"].tap()
        sleep(2)
        verifierLargeur(app)
        for b in ["Retourner", "Indice", "Reprendre"] where app.buttons[b].exists { XCTAssertTrue(app.buttons[b].isHittable, b) }
        XCTAssertTrue(app.buttons["options-partie"].isHittable)
        capturer("\(p)f-partie")
        app.buttons["options-partie"].tap()
        app.buttons["Abandonner"].firstMatch.tap()
        sleep(1)
        app.buttons["Abandonner"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["resultat"].waitForExistence(timeout: 10))
        sleep(1)
        XCTAssertTrue(app.buttons["Rejouer"].isHittable, "bouton Rejouer caché")
        capturer("\(p)g-fin")
    }

    @MainActor func testLancement() {
        let app = XCUIApplication()
        app.launchArguments = ["-essais"]
        measure(metrics: [XCTApplicationLaunchMetric()]) { app.launch() }
    }
}
