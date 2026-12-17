import SwiftUI

struct ProjectDetailScreen: View {
    @EnvironmentObject var state: AppState
    let project: ProjectRecord

    @State private var selectedCertID: String?
    @State private var selectedProfileID: String?
    @State private var isSigning = false
    @State private var progress: Double = 0
    @State private var logLines: [String] = []
    @State private var errorText: String?
    @State private var outputURL: URL?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                header

                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ИНФОРМАЦИЯ")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                        infoRow("Bundle ID", project.info.bundleId)
                        infoRow("Версия", "\(project.info.version) (\(project.info.build))")
                        infoRow("Исполняемый", project.info.executable)
                        infoRow("Архитектуры", project.info.architectures.joined(separator: ", "))
                        infoRow("Размер", ByteCountFormatter.string(fromByteCount: Int64(project.info.size), countStyle: .file))
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("СЕРТИФИКАТ")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                        if state.certs.isEmpty {
                            Text("Сначала импортируйте .p12 в разделе «Сертификат».")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                        } else {
                            Menu {
                                ForEach(state.certs) { c in
                                    Button(c.info.commonName) { selectedCertID = c.id }
                                }
                            } label: {
                                menuLabel(selectedCertID.flatMap { id in state.certs.first { $0.id == id } }?.info.commonName ?? "Выбрать сертификат")
                            }
                        }
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("ПРОФИЛЬ")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                        if state.profiles.isEmpty {
                            Text("Импортируйте .mobileprovision в разделе «Сертификат».")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                        } else {
                            Menu {
                                ForEach(state.profiles) { p in
                                    Button(p.info.name) { selectedProfileID = p.id }
                                }
                            } label: {
                                menuLabel(selectedProfileID.flatMap { id in state.profiles.first { $0.id == id } }?.info.name ?? "Выбрать профиль")
                            }
                        }
                    }
                }

                if isSigning || progress > 0 {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(isSigning ? "Подписание…" : (errorText == nil ? "Готово" : "Ошибка"))
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundColor(isSigning ? .white : (errorText == nil ? Theme.green : .red))
                                Spacer()
                                Text("\(Int(progress * 100))%")
                                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    .foregroundColor(Theme.textSecondary)
                            }
                            ProgressView(value: progress)
                                .tint(Theme.green)
                            if !logLines.isEmpty {
                                ScrollView {
                                    VStack(alignment: .leading, spacing: 4) {
                                        ForEach(Array(logLines.enumerated()), id: \.offset) { _, line in
                                            Text(line)
                                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                                .foregroundColor(Theme.textSecondary)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                        }
                                    }
                                }
                                .frame(maxHeight: 160)
                            }
                        }
                    }
                }

                if let outputURL {
                    ShareLink(item: outputURL) {
                        HStack(spacing: 10) {
                            Image(systemName: "square.and.arrow.up")
                            Text("Поделиться готовым IPA")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(LinearGradient(colors: [Theme.green, Theme.greenDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }

                Button(action: startSigning) {
                    HStack(spacing: 10) {
                        Image(systemName: "signature")
                        Text(isSigning ? "Подписание…" : "Подписать IPA")
                            .font(.system(size: 17, weight: .heavy, design: .rounded))
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                    .background(
                        LinearGradient(colors: [state.accentBlue ? Theme.blue : Theme.green, (state.accentBlue ? Theme.blue : Theme.green).opacity(0.82)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .opacity(canSign ? 1 : 0.45)
                }
                .buttonStyle(.plain)
                .disabled(!canSign || isSigning)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .navigationTitle("Проект")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if selectedCertID == nil { selectedCertID = state.certs.first?.id }
            if selectedProfileID == nil { selectedProfileID = state.profiles.first?.id }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            if !project.info.iconPath.isEmpty, let ui = UIImage(contentsOfFile: project.info.iconPath) {
                Image(uiImage: ui).resizable().frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(Theme.green.opacity(0.16)).frame(width: 64, height: 64)
                    Image(systemName: "shippingbox.fill").foregroundColor(Theme.green)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(project.info.displayName.isEmpty ? project.originalName : project.info.displayName)
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text(project.info.bundleId)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(Theme.textSecondary)
            }
            Spacer()
        }
    }

    private var canSign: Bool {
        selectedCertID != nil && selectedProfileID != nil
    }

    private func infoRow(_ k: String, _ v: String) -> some View {
        HStack(alignment: .top) {
            Text(k).font(.system(size: 13, weight: .medium, design: .rounded)).foregroundColor(Theme.textSecondary)
            Spacer()
            Text(v).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundColor(.white)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
    }

    private func menuLabel(_ text: String) -> some View {
        HStack {
            Text(text).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundColor(.white).lineLimit(1)
            Spacer()
            Image(systemName: "chevron.up.chevron.down").foregroundColor(Theme.textSecondary)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(Color.black.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func startSigning() {
        guard let certID = selectedCertID, let cert = state.certs.first(where: { $0.id == certID }),
              let profileID = selectedProfileID, let profile = state.profiles.first(where: { $0.id == profileID })
        else { return }
        let password = Keychain.read(forKey: "cert_\(cert.id)") ?? ""
        let outputName = state.makeOutputName(project: project)
        let outputPath = Storage.signedDir.appendingPathComponent(outputName).path
        let ipaPath = state.projectIPA(project).path
        let p12Path = state.certFile(cert).path
        let profilePath = state.profileFile(profile).path
        let workdir = Storage.workDir.path

        isSigning = true
        progress = 0
        logLines = []
        errorText = nil
        outputURL = nil

        DispatchQueue.global(qos: .userInitiated).async {
            let result = RustCore.signIPA(
                ipaPath: ipaPath,
                p12Path: p12Path,
                password: password,
                profilePath: profilePath,
                outputPath: outputPath,
                workdir: workdir,
                onProgress: { pct, msg in
                    DispatchQueue.main.async {
                        self.progress = min(1.0, max(0.0, pct / 100.0))
                        self.logLines.append(msg)
                    }
                }
            )
            DispatchQueue.main.async {
                isSigning = false
                logLines = result.log.isEmpty ? logLines : result.log
                if result.ok {
                    progress = 1
                    outputURL = URL(fileURLWithPath: result.outputPath)
                    let rec = SignedRecord(id: Storage.uniqueID(), fileName: outputName, projectName: project.info.displayName.isEmpty ? project.originalName : project.info.displayName, createdAt: Date())
                    state.signed.append(rec)
                    state.load()
                } else {
                    errorText = result.error
                    logLines.append("Ошибка: \(result.error)")
                }
            }
        }
    }
}
