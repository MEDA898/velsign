import SwiftUI
import UIKit

extension Dashboard {
  var importButton: some View {
    Button {
      store.picker = true
    } label: {
      Label("Импортировать файл", systemImage: "square.and.arrow.down")
        .font(.headline).frame(maxWidth: .infinity).padding(16).foregroundColor(.black)
        .background(accent, in: RoundedRectangle(cornerRadius: 19))
    }.disabled(store.working)
  }
  @ViewBuilder var projects: some View {
    if store.list(.project).isEmpty {
      VStack(spacing: 20) {
        Image(systemName: "shippingbox").font(.system(size: 66, weight: .medium)).foregroundColor(
          .secondary)
        Text("Нет проектов").font(.system(.title2, design: .rounded).weight(.heavy))
        Text(
          "Импортируйте IPA или TIPA, чтобы создать проект. Сертификаты и профили попадут в свой раздел автоматически."
        )
        .multilineTextAlignment(.center).foregroundColor(.secondary)
        importButton
      }.padding(.horizontal, 12).padding(.top, 100)
    } else {
      ForEach(store.list(.project)) { e in row(e) }
      importButton
    }
  }
  var credentials: some View {
    VStack(alignment: .leading, spacing: 16) {
      if let cert = store.current(.cert) {
        badge(cert)
      } else {
        Label("Импортируйте P12 и подходящий профиль mobileprovision", systemImage: "lock.shield")
          .glass()
      }
      LocalImports(store: store)
      ForEach([Kind.cert, .profile], id: \.self) { kind in
        HStack {
          Text(kind.title).font(.system(.title2, design: .rounded).weight(.heavy))
          Spacer()
          Button(kind == .cert ? "+ P12" : "+ Профиль") { store.picker = true }.disabled(
            store.working)
        }
        ForEach(store.list(kind)) { item in row(item) }
      }
    }
  }
  @ViewBuilder var files: some View {
    LocalImports(store: store)
    ForEach(Kind.allCases, id: \.self) { kind in
      Text(kind.title).font(.system(.title3, design: .rounded).weight(.heavy))
      if store.list(kind).isEmpty {
        Text("Нет файлов").foregroundColor(.secondary).glass()
      }
      ForEach(store.list(kind)) { item in row(item, archive: true) }
    }
    importButton
  }
  func badge(_ e: Entry) -> some View {
    let start = e.meta.start ?? 0
    let end = e.meta.end ?? 0
    let now = Date().timeIntervalSince1970
    let valid = start <= now && now < end
    let fraction = max(0, min(1, (end - now) / max(end - start, 1)))
    return VStack(alignment: .leading, spacing: 15) {
      HStack {
        Text("МОЙ СЕРТИФИКАТ").font(.system(.caption, design: .rounded).weight(.black))
          .foregroundColor(.secondary)
        Spacer()
        Text("VELSIGN").pill(accent)
      }
      Text(e.title).font(.system(.title, design: .rounded).weight(.black))
      Text(valid ? "● Действует по сроку" : "Вне срока действия").pill(valid ? .emerald : .orange)
      Text("до \(date(end))").font(.system(.title3, design: .rounded).weight(.heavy))
      ProgressView(value: fraction)
      Divider()
      copyLine("Team ID", e.meta.team ?? "—")
      status("Выдан", date(start))
      if let p = store.current(.profile) {
        Text("Устройства выбранного профиля").font(.caption.bold()).foregroundColor(.secondary)
        if let first = p.meta.devices?.first { copyLine("Первый UDID", first) }
        if p.meta.team != e.meta.team { Text("Team ID не совпадают").foregroundColor(.orange) }
      }
      Text("Отзыв и доверие Apple не проверяются.").font(.caption).foregroundColor(.secondary)
    }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
      .background(
        LinearGradient(
          colors: [accent.opacity(0.27), .black.opacity(0.65), Color.ocean.opacity(0.16)],
          startPoint: .topTrailing, endPoint: .bottomLeading),
        in: RoundedRectangle(cornerRadius: 26)
      )
      .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.15)))
  }
  func date(_ seconds: Double) -> String {
    Date(timeIntervalSince1970: seconds).formatted(
      Date.FormatStyle(date: .long, time: .omitted).locale(Locale(identifier: "ru_RU")))
  }
  func copyLine(_ label: String, _ value: String) -> some View {
    HStack {
      VStack(alignment: .leading) {
        Text(label).font(.caption.bold()).foregroundColor(.secondary)
        Text(value).font(.caption.monospaced()).textSelection(.enabled)
      }
      Spacer()
      Button("Копировать") { UIPasteboard.general.string = value }.font(.caption.bold())
    }
  }
  func row(_ e: Entry, archive: Bool = false) -> some View {
    let m = e.meta
    let selected = !archive && store.current(e.kind)?.id == e.id
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        if e.kind == .project {
          if let image = UIImage(
            contentsOfFile: e.folder.appendingPathComponent("preview.png").path)
          {
            Image(uiImage: image).resizable().frame(width: 50, height: 50).clipShape(
              RoundedRectangle(cornerRadius: 12))
          } else {
            Image(systemName: "cube.fill").font(.title).foregroundColor(accent)
          }
        }
        VStack(alignment: .leading, spacing: 4) {
          Text(archive ? e.filename : e.title).font(.headline).lineLimit(3)
          Text(archive ? e.date.formatted(date: .numeric, time: .shortened) : e.filename).font(
            .caption
          ).foregroundColor(.secondary)
        }
        Spacer()
        if selected { Image(systemName: "checkmark.circle.fill").foregroundColor(accent) }
      }
      if let id = m.bundle { copyLine(e.kind == .profile ? "App ID" : "Bundle ID", id) }
      if let size = m.size {
        Text(
          "Версия \(m.version ?? "—") • сборка \(m.build ?? "—")\n\(m.arch ?? "—") • \(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))\nИсполняемый файл — \(m.exe ?? "—")"
        )
        .font(.caption).foregroundColor(.secondary)
      }
      if let team = m.team { copyLine("Team ID", team) }
      if let end = m.end { Text("До \(date(end))").font(.subheadline.bold()) }
      if e.kind == .profile {
        DisclosureGroup(m.all == true ? "Все устройства" : "Устройства (\(m.devices?.count ?? 0))")
        {
          ForEach(m.devices ?? [], id: \.self) { id in copyLine("UDID", id) }
        }
        DisclosureGroup("Права профиля") {
          Text(m.rights ?? "—").font(.caption.monospaced()).textSelection(.enabled)
        }
      }
      if e.kind == .cert && archive {
        DisclosureGroup("Экспорт P12 с закрытым ключом") {
          Text("Передавайте только доверенному получателю.").font(.caption)
          ShareLink(item: e.url) { Label("Поделиться P12", systemImage: "square.and.arrow.up") }
        }
      }
      Divider()
      HStack(spacing: 18) {
        if !archive {
          Button(selected ? "Выбрано" : "Выбрать") { store.choose(e) }.disabled(selected)
          if e.kind == .project {
            Button("К подписи") {
              store.choose(e)
              store.tab = 0
            }
          }
        }
        Spacer()
        if e.kind != .cert {
          ShareLink(item: e.url) {
            Image(systemName: "square.and.arrow.up").frame(width: 32, height: 36)
          }.accessibilityLabel("Поделиться")
        }
        Button(role: .destructive) {
          deleting = e
        } label: {
          Image(systemName: "trash").frame(width: 32, height: 36)
        }.accessibilityLabel("Удалить")
      }.font(.subheadline.bold()).disabled(store.working)
    }.glass(selected ? accent.opacity(0.55) : .white.opacity(0.09))
  }
}

private struct LocalImports: View {
  @ObservedObject var store: Store
  @Environment(\.scenePhase) private var phase
  @State private var items: [URL] = []
  @State private var failed = false

  private func refresh() {
    do {
      let fm = FileManager.default
      let folder = try fm.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      let contents = try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
      items = contents.filter { VelSignImport.extensions.contains($0.pathExtension.lowercased()) }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
      failed = false
    } catch {
      items = []
      failed = true
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Label("Из папки VelSign", systemImage: "folder.fill").font(.headline)
        Spacer()
        Button("Обновить") { refresh() }.font(.caption.bold())
      }
      Text("Если файл серый, скопируйте его через «Файлы» → «На iPhone» → VelSign. Вернитесь сюда и нажмите на имя файла.")
        .font(.caption).foregroundColor(.secondary)
      if failed { Text("Не удалось прочитать папку").foregroundColor(.orange) }
      ForEach(items, id: \.self) { url in
        Divider()
        Button { store.opened(url) } label: {
          Label(url.lastPathComponent, systemImage: "square.and.arrow.down")
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
        }.disabled(store.working)
      }
      if !items.isEmpty {
        Text("После импорта удалите лишние копии P12 из этой папки в «Файлах».")
          .font(.caption).foregroundColor(.secondary)
      }
    }.glass().onAppear { refresh() }
      .onChange(of: phase) { value in if value == .active { refresh() } }
  }
}
