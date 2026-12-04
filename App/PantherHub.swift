import SwiftUI

/// Dos herramientas independientes dentro de la misma aplicación.
struct PantherHub: View {
    var body: some View {
        TabView {
            Editor()
                .tabItem { Label("Cielo Mod", systemImage: "cloud.sun.fill") }
            MainView()
                .tabItem { Label("Asset Editor", systemImage: "cube.transparent.fill") }
        }
        .tint(.cyan)
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
    }
}
