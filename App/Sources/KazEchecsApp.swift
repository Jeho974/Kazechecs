import SwiftUI

@main
struct KazEchecsApp: App {
    init() {
        Lancement.commencer()
        Essais.preparer()
        // Grands titres dans la même police à empattement que l'accueil.
        let base = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .largeTitle)
        if let d = base.withDesign(.serif)?.withSymbolicTraits(.traitBold) {
            UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFont(descriptor: d, size: 0), .foregroundColor: UIColor(Palette.encre)]
        }
    }
    var body: some Scene { WindowGroup { RacineVue() } }
}
