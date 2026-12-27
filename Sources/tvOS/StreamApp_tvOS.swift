import SwiftUI

@main
struct StreamApp_tvOS: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView()
                    .tabItem {
                        Label("Home", systemImage: "house.fill")
                    }
                
                AddonsView()
                    .tabItem {
                        Label("Add-ons", systemImage: "puzzlepiece.extension.fill")
                    }
            }
            .preferredColorScheme(.dark)
        }
    }
}
