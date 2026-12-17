import SwiftUI

struct FilesScreen: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                HStack {
                    Text("Файлы")
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    PillBadge(text: "Documents", color: Theme.green)
                }

                section("ПОДПИСАННЫЕ IPA", count: state.signed.count) {
                    ForEach(state.signed) { s in
                        fileRow(title: s.fileName, subtitle: s.projectName, url: state.signedFileURL(s)) {
                            state.deleteSigned(s)
                        }
                    }
                }

                section("ПРОЕКТЫ", count: state.projects.count) {
                    ForEach(state.projects) { p in
                        fileRow(title: p.originalName, subtitle: p.info.bundleId, url: state.projectIPA(p)) {
                            state.deleteProject(p)
                        }
                    }
                }

                section("СЕРТИФИКАТЫ", count: state.certs.count) {
                    ForEach(state.certs) { c in
                        fileRow(title: c.fileName, subtitle: c.info.commonName, url: state.certFile(c)) {
                            state.deleteCert(c)
                        }
                    }
                }

                section("ПРОФИЛИ", count: state.profiles.count) {
                    ForEach(state.profiles) { p in
                        fileRow(title: p.fileName, subtitle: p.info.name, url: state.profileFile(p)) {
                            state.deleteProfile(p)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, count: Int, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundColor(Theme.textSecondary)
                Spacer()
                Text("\(count)").font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundColor(Theme.textSecondary)
            }
            if count == 0 {
                GlassCard(padding: 14) {
                    Text("Пусто").font(.system(size: 13, weight: .medium, design: .rounded)).foregroundColor(Theme.textSecondary)
                }
            } else {
                content()
            }
        }
    }

    private func fileRow(title: String, subtitle: String, url: URL, onDelete: @escaping () -> Void) -> some View {
        GlassCard(padding: 12) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundColor(.white).lineLimit(1)
                    Text(subtitle).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundColor(Theme.textSecondary).lineLimit(1)
                }
                Spacer()
                ShareLink(item: url) {
                    Image(systemName: "square.and.arrow.up").foregroundColor(Theme.green)
                }
                Button(action: onDelete) {
                    Image(systemName: "trash").foregroundColor(.red.opacity(0.8))
                }.buttonStyle(.plain)
            }
        }
    }
}
