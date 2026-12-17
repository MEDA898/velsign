import SwiftUI

struct HomeScreen: View {
    @EnvironmentObject var state: AppState
    @State private var showQuickAlert = false

    private var accent: Color {
        state.accentBlue ? Theme.blue : Theme.green
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                ScreenHeader(
                    title: "VELSIGN",
                    subtitle: "IPA Signer • Rust Core",
                    badge: "iOS"
                )

                GlassCard {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Theme.green)
                            .frame(width: 10, height: 10)
                            .shadow(color: Theme.green, radius: 6)

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Готово к запуску")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("Rust Core \(RustCore.version) • \(RustCore.arch) • \(RustCore.isHealthy ? "OK" : "ERR")")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                        }
                        Spacer()
                        PillBadge(text: RustCore.arch, color: Theme.green)
                    }
                }

                PrimarySplitButton(
                    title: "ПОДПИСАТЬ IPA",
                    subtitle: "Локальный движок zsign • Rust",
                    action: { state.selectedTab = .projects },
                    trailingAction: { showQuickAlert = true },
                    color: accent
                )

                GlassCard(padding: 16, borderColor: Theme.amber.opacity(0.45)) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("> ТЕКУЩИЙ РЕЛИЗ: v\(RustCore.version)")
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .foregroundColor(Theme.amber)
                            Spacer()
                            PillBadge(text: "ALPHA", color: Theme.amber)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            bullet("Rust-ядро подключено как staticlib")
                            bullet("Интерфейс на SwiftUI • 5 вкладок")
                            bullet("Следующий шаг: импорт .p12 и .mobileprovision")
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("СЕРТИФИКАТ И ПРОФИЛЬ")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.textSecondary)
                        .padding(.horizontal, 4)

                    GlassCard {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Theme.green.opacity(0.16))
                                        .frame(width: 44, height: 44)
                                    Image(systemName: "person.2.fill")
                                        .foregroundColor(Theme.green)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(state.hasCertificate ? "Сертификат подключён" : "Сертификат не подключён")
                                        .font(.system(size: 17, weight: .bold, design: .rounded))
                                        .foregroundColor(.white)
                                    Text("Добавьте .p12 и .mobileprovision в разделе «Сертификат», чтобы подписывать IPA локально.")
                                        .font(.system(size: 13, weight: .medium, design: .rounded))
                                        .foregroundColor(Theme.textSecondary)
                                }
                            }

                            Button {
                                state.selectedTab = .certificate
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "plus.circle.fill")
                                    Text("Открыть Сертификат")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(accent)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(accent.opacity(0.12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(accent.opacity(0.5), lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .alert("Быстрые действия", isPresented: $showQuickAlert) {
            Button("Импортировать IPA") { state.selectedTab = .projects }
            Button("Импортировать .p12") { state.selectedTab = .certificate }
            Button("Закрыть", role: .cancel) {}
        } message: {
            Text("В Фазе 1 доступны переходы между разделами. Импорт файлов подключается в Фазах 2–3.")
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .foregroundColor(Theme.amber)
            Text(text)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(Color(hex: "D8DEE9"))
        }
    }
}
