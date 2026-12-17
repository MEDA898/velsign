import SwiftUI

@main
struct VelSignApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .preferredColorScheme(.dark)
                .tint(Theme.green)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Theme.bgTop, Theme.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            if state.particlesEnabled {
                ParticlesBackground()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            Group {
                switch state.selectedTab {
                case .home:
                    HomeScreen()
                case .projects:
                    ProjectsScreen()
                case .certificate:
                    CertificateScreen()
                case .files:
                    FilesScreen()
                case .settings:
                    SettingsScreen()
                }
            }
            .safeAreaInset(edge: .bottom) {
                FloatingTabBar()
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }
        }
    }
}
