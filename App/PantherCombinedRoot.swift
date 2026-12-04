import SwiftUI

/// Mantiene intacta la pantalla original de Panther y permite entrar a Cielo Mod.
struct PantherCombinedRoot<Content: View>: View {
    private let panther: Content
    @State private var selection = 0

    init(@ViewBuilder panther: () -> Content) {
        self.panther = panther()
    }

    var body: some View {
        TabView(selection: $selection) {
            Editor()
                .tabItem { Label("Cielo Mod", systemImage: "cloud.sun.fill") }
                .tag(0)
            panther
                .tabItem { Label("Panther iOS", systemImage: "shield.fill") }
                .tag(1)
            MainView()
                .tabItem { Label("Asset Editor", systemImage: "cube.transparent.fill") }
                .tag(2)
        }
        .tint(.cyan)
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
    }
}
