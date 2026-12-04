import SwiftUI

struct PantherCombinedRoot<Content: View>: View {
    private let panther: Content
    @State private var selection = 0

    init(@ViewBuilder panther: () -> Content) {
        self.panther = panther()
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Editor().opacity(selection == 0 ? 1 : 0)
                    .allowsHitTesting(selection == 0).accessibilityHidden(selection != 0)
                panther.opacity(selection == 1 ? 1 : 0)
                    .allowsHitTesting(selection == 1).accessibilityHidden(selection != 1)
                MainView().opacity(selection == 2 ? 1 : 0)
                    .allowsHitTesting(selection == 2).accessibilityHidden(selection != 2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            HStack(spacing: 8) {
                item(0, "Cielo Mod", "cloud.sun.fill")
                item(1, "Panther iOS", "shield.fill")
                item(2, "Asset Editor", "cube.transparent.fill")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background {
                Color(red: 0.045, green: 0.05, blue: 0.075)
                    .ignoresSafeArea(edges: .bottom)
            }
            .overlay(alignment: .top) {
                Rectangle().fill(Color.white.opacity(0.15)).frame(height: 1)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
    }

    private func item(_ index: Int, _ title: String, _ symbol: String) -> some View {
        let active = selection == index
        let accent: Color = index == 1 ? .pink : .cyan
        return Button {
            selection = index
        } label: {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(active ? accent : Color.white.opacity(0.75))
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(active ? accent.opacity(0.13) : Color.white.opacity(0.045),
                        in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(active ? accent.opacity(0.8) : Color.white.opacity(0.12), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
