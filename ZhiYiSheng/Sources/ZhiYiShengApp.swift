import SwiftUI
import AppIntents

@main
struct ZhiYiShengApp: App {
    init() {
        FinderShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
