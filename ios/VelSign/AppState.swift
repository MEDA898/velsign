import SwiftUI

enum AppTab: Int, CaseIterable, Identifiable {
    case home, projects, certificate, files, settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return "Главная"
        case .projects: return "Проекты"
        case .certificate: return "Сертификат"
        case .files: return "Файлы"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .home: return "play.circle.fill"
        case .projects: return "shippingbox.fill"
        case .certificate: return "checkmark.seal.fill"
        case .files: return "folder.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

final class AppState: ObservableObject {
    @Published var selectedTab: AppTab = .home
    @Published var hasCertificate: Bool = false
    @Published var accentBlue: Bool = false
    @Published var particlesEnabled: Bool = true
    @Published var autoReplaceBundleID: Bool = true
    @Published var stripDeviceRestrictions: Bool = false
    @Published var preserveOriginalSignature: Bool = false
    @Published var outputTemplate: String = "{name}_{version}_signed.ipa"
}
