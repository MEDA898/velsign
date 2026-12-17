import SwiftUI
import UniformTypeIdentifiers

struct ProjectsScreen: View {
    @EnvironmentObject var state: AppState
    @State private var showImporter = false
    @State private var errorMessage: String?
    @State private var showError = false

    private var ipaTypes: [UTType] {
        var types: [UTType] = []
        if let ipa = UTType(filenameExtension: "ipa") { types.append(ipa) }
        if let tipa = UTType(filenameExtension: "tipa") { types.append(tipa) }
        if types.isEmpty { types = [.data] }
        return types
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if state.projects.isEmpty {
                    emptyState
                } else {
                    listState
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .fileImporter(isPresented: $showImporter, allowedContentTypes: ipaTypes, allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first, let err = state.importIPA(from: url) {
                        errorMessage = err; showError = true
                    }
                case .failure(let err):
                    errorMessage = err.localizedDescription; showError = true
                }
            }
            .alert("Ошибка импорта", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorMessage ?? "") }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            topBar
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "shippingbox")
                    .font(.system(size: 54, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.45))
                Text("Нет проектов")
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text("Импортируйте IPA/TIPA, чтобы создать проект.\nДругие файлы будут маршрутизироваться автоматически.")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                Button { showImporter = true } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "square.and.arrow.down").font(.system(size: 18, weight: .bold))
                        Text("Импортировать файл").font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 28)
                    .frame(height: 54)
                    .background(LinearGradient(colors: [Theme.green, Theme.greenDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: Theme.green.opacity(0.3), radius: 14, y: 6)
                }.buttonStyle(.plain).padding(.top, 6)
            }
            Spacer(); Spacer()
        }
    }

    private var listState: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    ForEach(state.projects) { project in
                        NavigationLink {
                            ProjectDetailScreen(project: project)
                        } label: {
                            projectRow(project)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button {} label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Theme.green)
                    .frame(width: 42, height: 42)
                    .background(Color.white.opacity(0.06))
                    .clipShape(Circle())
            }
            Spacer()
            Text("Проекты")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Spacer()
            Button { showImporter = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Theme.green)
                    .frame(width: 42, height: 42)
                    .background(Color.white.opacity(0.06))
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func projectRow(_ project: ProjectRecord) -> some View {
        GlassCard {
            HStack(spacing: 14) {
                iconView(for: project)
                VStack(alignment: .leading, spacing: 4) {
                    Text(project.info.displayName.isEmpty ? project.originalName : project.info.displayName)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(project.info.bundleId)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(Theme.textSecondary)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        PillBadge(text: "v\(project.info.version)", color: Theme.blue)
                        PillBadge(text: project.info.architectures.first ?? "arm64", color: Theme.green)
                        Text(byteString(project.info.size))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundColor(Theme.textSecondary)
            }
        }
    }

    @ViewBuilder
    private func iconView(for project: ProjectRecord) -> some View {
        if !project.info.iconPath.isEmpty, let ui = UIImage(contentsOfFile: project.info.iconPath) {
            Image(uiImage: ui)
                .resizable()
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(Theme.green.opacity(0.16)).frame(width: 52, height: 52)
                Image(systemName: "shippingbox.fill").foregroundColor(Theme.green)
            }
        }
    }

    private func byteString(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
}
