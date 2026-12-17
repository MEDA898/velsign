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
                    VStack(alignment: .leading, spacing: 14) {
                        Text("ПОДПИСЬ ПО УМОЛЧАНИЮ")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.textSecondary)

                        toggleRow("Заменять Bundle ID", isOn: $state.autoReplaceBundleID)
                        Divider().background(Color.white.opacity(0.08))
                        toggleRow("Убирать ограничения устройств", isOn: $state.stripDeviceRestrictions)
                        Divider().background(Color.white.opacity(0.08))
                        toggleRow("Сохранять оригинальную подпись", isOn: $state.preserveOriginalSignature)
                    }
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

                        toggleRow("Синий акцент (как dorittSign)", isOn: $state.accentBlue)
                        Divider().background(Color.white.opacity(0.08))
                        toggleRow("Фоновые частицы", isOn: $state.particlesEnabled)
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ДИАГНОСТИКА RUST CORE")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.textSecondary)

                        infoRow("Версия ядра", RustCore.version)
                        infoRow("Архитектура", RustCore.arch)
                        infoRow("Self-test", RustCore.isHealthy ? "OK" : "FAILED")
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
        }
        .tint(Theme.green)
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(Theme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
        }
    }
}
