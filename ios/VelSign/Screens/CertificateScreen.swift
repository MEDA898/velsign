import SwiftUI
import UIKit

struct CertificateScreen: View {
    @EnvironmentObject var state: AppState
    @State private var showAlert = false
    private let demoUDID = "00008140-001E1CE80C86801C"

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                HStack {
                    Button {} label: {
                        Text("Изменить")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .frame(height: 40)
                            .background(Color.white.opacity(0.07))
                            .clipShape(Capsule())
                    }
                    Spacer()
                    Text("Мой сертификат")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Button { showAlert = true } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 40, height: 40)
                            .background(Color.white.opacity(0.07))
                            .clipShape(Circle())
                    }
                }

                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(Theme.textSecondary)
                    Text("Поиск")
                        .foregroundColor(Theme.textSecondary)
                    Spacer()
                }
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Сертификат VelSign")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                        Spacer()
                        PillBadge(text: "VelSign", color: Theme.blue)
                    }

                    Text("iPhone ...801C")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)

                    HStack(spacing: 8) {
                        Circle().fill(Theme.green).frame(width: 8, height: 8)
                        Text("Действует")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.green)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Theme.green.opacity(0.15))
                    .clipShape(Capsule())

                    VStack(alignment: .leading, spacing: 4) {
                        Text("до 13 ноября 2027 г.")
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        Text("ещё 331 день")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.12))
                            Capsule()
                                .fill(LinearGradient(colors: [Theme.blue, Color(hex: "60A5FA")], startPoint: .leading, endPoint: .trailing))
                                .frame(width: geo.size.width * 0.78)
                        }
                    }
                    .frame(height: 7)

                    Text("Сертификат (привязан по UDID)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.top, 4)

                    HStack(spacing: 10) {
                        Text(demoUDID)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(Color(hex: "D8DEE9"))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer()
                        Button {
                            UIPasteboard.general.string = demoUDID
                        } label: {
                            Text("Копировать")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .frame(height: 38)
                                .background(Theme.blue)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .padding(12)
                    .background(Color.black.opacity(0.35))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    HStack {
                        Text("Команда")
                            .foregroundColor(Theme.textSecondary)
                        Spacer()
                        Text("roy dixon")
                            .foregroundColor(.white)
                            .fontWeight(.bold)
                    }
                    .font(.system(size: 14, design: .rounded))

                    HStack {
                        Text("Выдан")
                            .foregroundColor(Theme.textSecondary)
                        Spacer()
                        Text("16 ноября 2026 г.")
                            .foregroundColor(.white)
                            .fontWeight(.bold)
                    }
                    .font(.system(size: 14, design: .rounded))
                }
                .padding(18)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "111827"), Color(hex: "172554")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Theme.blue.opacity(0.35), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                Text("Демо-карточка • импорт реального .p12 и .mobileprovision подключается в Фазе 2")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(Theme.textSecondary)
                    .multilineTextAlignment(.center)

                GlassCard {
                    VStack(spacing: 10) {
                        Button { showAlert = true } label: {
                            HStack {
                                Image(systemName: "key.fill")
                                Text("Импортировать .p12 сертификат")
                                    .fontWeight(.bold)
                                Spacer()
                            }
                            .font(.system(size: 15, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .frame(height: 48)
                            .background(Theme.blue.opacity(0.18))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)

                        Button { showAlert = true } label: {
                            HStack {
                                Image(systemName: "doc.badge.gearshape")
                                Text("Импортировать .mobileprovision")
                                    .fontWeight(.bold)
                                Spacer()
                            }
                            .font(.system(size: 15, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .frame(height: 48)
                            .background(Theme.green.opacity(0.16))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .alert("Импорт сертификата", isPresented: $showAlert) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text("Парсер PKCS#12 и .mobileprovision на Rust подключается в Фазе 2.")
        }
    }
}
