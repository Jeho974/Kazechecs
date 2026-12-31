import SwiftUI

@main
struct KazEchecsApp: App {
    init() { Essais.preparer() }
    var body: some Scene { WindowGroup { RacineVue() } }
}
