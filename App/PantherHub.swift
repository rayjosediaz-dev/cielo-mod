import SwiftUI

/// One IPA with two independent editors; neither editor's state is discarded by switching tabs.
struct PantherHub: View {
    var body: some View {
        TabView {
            Editor()
                .tabItem { Label("Sky Editor", systemImage: "cloud.sun.fill") }
            MainView()
                .tabItem { Label("Asset Editor", systemImage: "cube.transparent.fill") }
        }
        .tint(.cyan)
        .preferredColorScheme(.dark)
    }
}
