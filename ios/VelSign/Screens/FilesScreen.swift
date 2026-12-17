import SwiftUI

struct FilesScreen: View {
    private let sections: [(String, String, String)] = [
        ("IPA / TIPA проекты", "shippingbox.fill", "0 файлов"),
        ("Сертификаты .p12", "key.fill", "не импортированы"),
        ("Профили .mobileprovision", "doc.text.fill", "не импортированы"),
        ("Подписанные IPA", "checkmark.seal.fill", "пока нет")
    ]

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

                ForEach(sections, id: \.0) { item in
                    GlassCard {
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Theme.green.opacity(0.14))
                                    .frame(width: 44, height: 44)
                                Image(systemName: item.1)
                                    .foregroundColor(Theme.green)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.0)
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                Text(item.2)
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundColor(Theme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(Theme.textSecondary)
                        }
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Хранилище")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text("Импортированные файлы будут сохраняться в песочнице приложения (Documents) и отображаться здесь.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
    }
}
