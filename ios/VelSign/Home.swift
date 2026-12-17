import SwiftUI

extension Dashboard {
  var home: some View {
    VStack(spacing: 16) {
      HStack(spacing: 13) {
        Image(systemName: "cube.fill").font(.system(size: 30)).frame(width: 58, height: 58)
          .background(accent.gradient, in: RoundedRectangle(cornerRadius: 17))
          .shadow(color: accent.opacity(0.32), radius: 15)
        VStack(alignment: .leading, spacing: 2) {
          HStack {
            Text("VELSIGN").font(.system(.title, design: .rounded).weight(.black))
            Text("iOS").pill(accent)
          }
          Text("Локальная подпись • Rust").font(.caption.bold()).foregroundColor(.secondary)
        }
        Spacer()
        Button {
          store.picker = true
        } label: {
          Image(systemName: "square.and.arrow.down").font(.title2.bold()).frame(
            width: 44, height: 44
          )
          .background(accent.opacity(0.12), in: Circle())
        }.accessibilityLabel("Импортировать").disabled(store.working)
      }.padding(.bottom, 5)
      HStack {
        Circle().fill(diagnostic?.ok == true ? Color.emerald : Color.amber).frame(
          width: 10, height: 10)
        VStack(alignment: .leading, spacing: 4) {
          Text(diagnostic?.ok == true ? "Ядро готово" : "Проверьте диагностику").font(.headline)
          Text(store.current(.project)?.title ?? "Выберите IPA или TIPA").font(.caption)
            .foregroundColor(.secondary).lineLimit(1)
        }
        Spacer()
        Text(diagnostic?.arch == "aarch64" ? "ARM64" : diagnostic?.arch ?? "—").pill(accent)
      }.glass()
      HStack(spacing: 0) {
        Button {
          store.sign(pattern)
        } label: {
          Label("ПОДПИСАТЬ IPA", systemImage: "signature").font(
            .system(.title3, design: .rounded).weight(.black)
          ).minimumScaleFactor(0.75).lineLimit(1)
            .frame(maxWidth: .infinity).frame(height: 74).contentShape(Rectangle())
        }
        Rectangle().fill(.black.opacity(0.2)).frame(width: 1, height: 35)
        Menu {
          Button("Импортировать файл") { store.picker = true }
          ForEach(store.list(.project)) { e in Button(e.title) { store.choose(e) } }
          Button("Параметры подписи") { store.tab = 4 }
        } label: {
          Image(systemName: "chevron.down").font(.headline.bold()).frame(width: 64, height: 74)
        }
      }.foregroundColor(.black).tint(.black).background(
        accent.gradient, in: RoundedRectangle(cornerRadius: 24)
      )
      .disabled(store.working).opacity(store.working ? 0.6 : 1)
      if store.signing || store.progress.log != nil {
        VStack(alignment: .leading, spacing: 9) {
          HStack {
            Text("Журнал подписи").bold()
            Spacer()
            Text("\(store.progress.percent ?? 0)%").monospacedDigit()
          }
          ProgressView(value: Double(store.progress.percent ?? 0), total: 100)
          Text((store.progress.log ?? []).joined(separator: "\n")).font(.caption).foregroundColor(
            .secondary
          ).textSelection(.enabled)
          if let file = store.last {
            ShareLink(item: file.url) {
              Label("Сохранить или отправить", systemImage: "square.and.arrow.up").bold()
            }
          }
        }.glass()
      }
      VStack(alignment: .leading, spacing: 10) {
        HStack {
          Text("СОСТОЯНИЕ ПОДПИСИ").font(.system(.subheadline, design: .rounded).weight(.black))
          Spacer()
          Text("0.1.1").pill(.amber)
        }
        status("Проект", store.current(.project)?.title)
        status("Профиль", store.current(.profile)?.title)
        status(
          "Bundle ID",
          store.replacement.isEmpty ? store.current(.project)?.meta.bundle : store.replacement)
      }.foregroundColor(.amber).glass(.amber.opacity(0.65))
      VStack(alignment: .leading, spacing: 12) {
        Label(
          store.current(.cert)?.title ?? "Добавьте сертификат", systemImage: "checkmark.seal.fill"
        ).font(.headline)
        Text("Проверка соответствия сертификата и профиля выполняется при подписи.").font(
          .subheadline
        ).foregroundColor(.secondary)
        Button {
          store.tab = 2
        } label: {
          Text("Открыть сертификаты").bold().frame(maxWidth: .infinity).padding(12)
            .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 15))
        }
      }.glass()
    }
  }
  func status(_ label: String, _ value: String?) -> some View {
    HStack(alignment: .top) {
      Text(label).bold()
      Spacer()
      Text(value ?? "Не выбран").multilineTextAlignment(.trailing).lineLimit(2)
    }.font(.subheadline)
  }
  var settings: some View {
    VStack(alignment: .leading, spacing: 18) {
      VStack(alignment: .leading, spacing: 14) {
        Label("Внешний вид", systemImage: "paintbrush.fill").font(.headline)
        Picker("Цвет", selection: $blue) {
          Text("Зелёный").tag(false)
          Text("Синий").tag(true)
        }.pickerStyle(.segmented)
        Toggle("Фоновые частицы", isOn: $particles)
      }.glass()
      VStack(alignment: .leading, spacing: 12) {
        Label("Параметры подписи", systemImage: "signature").font(.headline)
        Text("Шаблон имени").font(.caption.bold()).foregroundColor(.secondary)
        TextField("{name}_{version}_signed.ipa", text: $pattern).textFieldStyle(.roundedBorder)
          .textInputAutocapitalization(.never).autocorrectionDisabled()
        if let app = store.current(.project) {
          Text(Entry.output(pattern, app)).font(.caption).foregroundColor(accent)
        }
        Text("Новый Bundle ID для выбранного проекта").font(.caption.bold()).foregroundColor(
          .secondary)
        TextField(
          store.current(.project)?.meta.bundle ?? "Оставить исходный", text: $store.replacement
        )
        .textFieldStyle(.roundedBorder).textInputAutocapitalization(.never).autocorrectionDisabled()
        .disabled(store.current(.project) == nil)
        Text(
          "Исходный архив сохраняется. Список разрешённых устройств определяет профиль. Поддерживаются базовые права приложения без расширений."
        ).font(.caption).foregroundColor(.secondary)
      }.glass()
      VStack(alignment: .leading, spacing: 12) {
        Label("Диагностика", systemImage: "waveform.path.ecg").font(.headline)
        status("Версия Rust-ядра", diagnostic?.name)
        status("Архитектура", diagnostic?.arch)
        status("Самопроверка SHA-256", diagnostic?.ok == true ? "Успешно" : "Ошибка")
        Button("Проверить снова") { diagnostic = try? Core.call(["op": "test"]) }
      }.glass()
    }
  }
}
