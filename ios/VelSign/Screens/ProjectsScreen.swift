import SwiftUI

struct ProjectsScreen: View {
    @State private var showImportAlert = false

    var body: some View {
        VStack(spacing: 0) {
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
                Button { showImportAlert = true } label: {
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

                Button {
                    showImportAlert = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 18, weight: .bold))
                        Text("Импортировать файл")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 28)
                    .frame(height: 54)
                    .background(
                        LinearGradient(
                            colors: [Theme.green, Theme.greenDark],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: Theme.green.opacity(0.3), radius: 14, y: 6)
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
            }

            Spacer()
            Spacer()
        }
        .alert("Импорт файла", isPresented: $showImportAlert) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text("Выбор .ipa/.tipa через системный fileImporter будет подключён в Фазе 3.")
        }
    }
}
