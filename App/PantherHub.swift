import SwiftUI

/// Tres herramientas independientes dentro de la misma aplicación.
struct PantherHub: View {
    var body: some View {
        TabView {
            Editor()
                .tabItem { Label("Sky Editor", systemImage: "cloud.sun.fill") }
            MainView()
                .tabItem { Label("Asset Editor", systemImage: "cube.transparent.fill") }
            PantherPatchesTab()
                .tabItem { Label("Panther iOS", systemImage: "shield.lefthalf.filled") }
        }
        .tint(.cyan)
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
    }
}
