import SwiftUI

@main
struct AlDiaApp: App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(\.locale, Locale(identifier: "es"))
        }
    }
}
