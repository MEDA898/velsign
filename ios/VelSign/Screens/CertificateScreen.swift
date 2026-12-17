import SwiftUI
import UniformTypeIdentifiers

struct CertificateScreen: View {
    @EnvironmentObject var state: AppState
    @State private var showP12Importer = false
    @State private var showProfileImporter = false
    @State private var pendingP12URL: URL?
    @State private var passwordField = ""
    @State private var showPasswordPrompt = false
    @State private var errorMessage: String?
    @State private var showError = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                HStack {
                    Text("Сертификат")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    PillBadge(text: "\(state.certs.count) .p12 • \(state.profiles.count) профилей", color: Theme.blue)
                }

                if let latest = state.certs.last {
                    cardView(latest)
                } else {
                    emptyCertCard
                }

                sectionTitle("СЕРТИФИКАТЫ")
                VStack(spacing: 10) {
                    ForEach(state.certs) { c in
                        certRow(c)
                    }
                    Button { showP12Importer = true } label: {
                        HStack {
                            Image(systemName: "key.fill")
                            Text("Импортировать .p12")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                            Spacer()
                        }
                        .foregroundColor(Theme.blue)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(Theme.blue.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }.buttonStyle(.plain)
                }

                sectionTitle("ПРОФИЛИ")
                VStack(spacing: 10) {
                    ForEach(state.profiles) { p in
                        profileRow(p)
                    }
                    Button { showProfileImporter = true } label: {
                        HStack {
                            Image(systemName: "doc.badge.gearshape")
                            Text("Импортировать .mobileprovision")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                            Spacer()
                        }
                        .foregroundColor(Theme.green)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(Theme.green.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .fileImporter(isPresented: $showP12Importer, allowedContentTypes: [UTType(filenameExtension: "p12") ?? .data], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first {
                pendingP12URL = url
                passwordField = ""
                showPasswordPrompt = true
            }
        }
        .fileImporter(isPresented: $showProfileImporter, allowedContentTypes: [UTType(filenameExtension: "mobileprovision") ?? .data], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first {
                if let err = state.importProfile(from: url) {
                    errorMessage = err; showError = true
                }
            }
        }
        .alert("Пароль .p12", isPresented: $showPasswordPrompt) {
            SecureField("Пароль", text: $passwordField)
            Button("Импортировать") {
                if let url = pendingP12URL {
                    if let err = state.importP12(from: url, password: passwordField) {
                        errorMessage = err; showError = true
                    }
                }
                pendingP12URL = nil
                passwordField = ""
            }
            Button("Отмена", role: .cancel) { pendingP12URL = nil }
        } message: {
            Text("Введите пароль для импорта сертификата")
        }
        .alert("Ошибка", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
    }

    private func sectionTitle(_ t: String) -> some View {
        HStack {
            Text(t).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundColor(Theme.textSecondary)
            Spacer()
        }
    }

    private var emptyCertCard: some View {
        GlassCard {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(Theme.blue.opacity(0.16)).frame(width: 44, height: 44)
                    Image(systemName: "key.fill").foregroundColor(Theme.blue)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Сертификат не добавлен")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text("Импортируйте .p12 и введите пароль")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(Theme.textSecondary)
                }
                Spacer()
            }
        }
    }

    private func cardView(_ record: CertRecord) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Сертификат VelSign")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(Theme.textSecondary)
                Spacer()
                PillBadge(text: "VelSign", color: Theme.blue)
            }
            Text(record.info.commonName)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(2)
            HStack(spacing: 8) {
                Circle().fill(Theme.green).frame(width: 8, height: 8)
                Text("Действует")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.green)
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Theme.green.opacity(0.15)).clipShape(Capsule())

            VStack(alignment: .leading, spacing: 4) {
                Text("до \(record.info.notAfter)")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text("выдан \(record.info.notBefore)")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(Theme.textSecondary)
            }

            Text("Team ID")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            HStack(spacing: 10) {
                Text(record.info.teamId)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundColor(Color(hex: "D8DEE9"))
                Spacer()
                Button {
                    UIPasteboard.general.string = record.info.teamId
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
        }
        .padding(18)
        .background(LinearGradient(colors: [Color(hex: "111827"), Color(hex: "172554")], startPoint: .topLeading, endPoint: .bottomTrailing))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Theme.blue.opacity(0.35), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func certRow(_ c: CertRecord) -> some View {
        GlassCard(padding: 12) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(Theme.blue.opacity(0.16)).frame(width: 40, height: 40)
                    Image(systemName: "key.fill").foregroundColor(Theme.blue).font(.system(size: 15))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(c.info.commonName).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundColor(.white).lineLimit(1)
                    Text(c.info.teamId).font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundColor(Theme.textSecondary)
                }
                Spacer()
                Button { state.deleteCert(c) } label: {
                    Image(systemName: "trash").foregroundColor(.red.opacity(0.8))
                }.buttonStyle(.plain)
            }
        }
    }

    private func profileRow(_ p: ProfileRecord) -> some View {
        GlassCard(padding: 12) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(Theme.green.opacity(0.16)).frame(width: 40, height: 40)
                    Image(systemName: "doc.text.fill").foregroundColor(Theme.green).font(.system(size: 15))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(p.info.name).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundColor(.white).lineLimit(1)
                    Text("\(p.info.deviceCount) устройств • \(p.info.appId)").font(.system(size: 11, weight: .medium, design: .monospaced)).foregroundColor(Theme.textSecondary).lineLimit(1)
                }
                Spacer()
                Button { state.deleteProfile(p) } label: {
                    Image(systemName: "trash").foregroundColor(.red.opacity(0.8))
                }.buttonStyle(.plain)
            }
        }
    }
}
