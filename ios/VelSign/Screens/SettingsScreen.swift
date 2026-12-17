import SwiftUI

struct SettingsScreen: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                HStack {
                    Text("Настройки")
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("ИМЯ ВЫХОДНОГО ФАЙЛА")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                        TextField("", text: $state.outputTemplate)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .frame(height: 44)
                            .background(Color.black.opacity(0.3))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        Text("Доступно: {name}, {version}, {bundle}")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("ВНЕШНИЙ ВИД")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                        Toggle(isOn: $state.accentBlue) {
                            Text("Синий акцент").font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundColor(.white)
                        }.tint(Theme.green)
                        Divider().background(Color.white.opacity(0.08))
                        Toggle(isOn: $state.particlesEnabled) {
                            Text("Фоновые частицы").font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundColor(.white)
                        }.tint(Theme.green)
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ДИАГНОСТИКА RUST CORE")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                        infoRow("Версия", RustCore.version)
                        infoRow("Архитектура", RustCore.arch)
                        infoRow("Self-test", RustCore.isHealthy ? "OK" : "FAILED")
                        infoRow("Сертификаты", "\(state.certs.count)")
                        infoRow("Профили", "\(state.profiles.count)")
                        infoRow("Проекты", "\(state.projects.count)")
                        infoRow("Подписано", "\(state.signed.count)")
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
    }

    private func infoRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).font(.system(size: 14, weight: .medium, design: .rounded)).foregroundColor(Theme.textSecondary)
            Spacer()
            Text(v).font(.system(size: 14, weight: .bold, design: .monospaced)).foregroundColor(.white)
        }
    }
}
