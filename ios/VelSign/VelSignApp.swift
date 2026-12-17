import Combine
import SwiftUI
import UniformTypeIdentifiers

@main
struct VelSignApp: App {
  var body: some Scene {
    WindowGroup {
      Dashboard().environment(\.locale, Locale(identifier: "ru_RU")).preferredColorScheme(.dark)
    }
  }
}

extension Color {
  static let emerald = Color(red: 34 / 255, green: 214 / 255, blue: 115 / 255)
  static let ocean = Color(red: 59 / 255, green: 130 / 255, blue: 246 / 255)
  static let amber = Color(red: 245 / 255, green: 185 / 255, blue: 66 / 255)
}
extension View {
  func glass(_ border: Color = .white.opacity(0.09)) -> some View {
    padding(18).frame(maxWidth: .infinity, alignment: .leading)
      .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
      .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(border))
  }
  func pill(_ color: Color) -> some View {
    font(.caption.bold()).foregroundColor(color).padding(.horizontal, 10).padding(.vertical, 6)
      .background(color.opacity(0.14), in: Capsule())
  }
}
struct Particles: View {
  private func draw(_ context: inout GraphicsContext, _ size: CGSize, _ t: Double) {
    let width = Double(size.width)
    let height = Double(size.height) + 10.0
    for n in 1...44 {
      let i = Double(n)
      let base: Double = (sin(i * 42.31) + 1.0) * 0.5
      let x = width * base + sin(t / 7.0 + i) * 9.0
      let speed = Double(2 + n % 6)
      let y = (t * speed + i * 87.6).truncatingRemainder(dividingBy: height)
      let r = CGFloat(2 + n % 4)
      let rect = CGRect(x: CGFloat(x), y: CGFloat(y), width: r, height: r)
      context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(0.18)))
    }
  }

  var body: some View {
    TimelineView(.animation(minimumInterval: 0.05)) { frame in
      Canvas { context, size in
        draw(&context, size, frame.date.timeIntervalSinceReferenceDate)
      }
    }.allowsHitTesting(false).accessibilityHidden(true)
  }
}
struct Dashboard: View {
  @StateObject var store = Store()
  @AppStorage("blue") var blue = false
  @AppStorage("particles") var particles = true
  @AppStorage("pattern") var pattern = "{name}_{version}_signed.ipa"
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  @State private var password = ""
  @State var deleting: Entry?
  @State var diagnostic = try? Core.call(["op": "test"])
  var accent: Color { blue ? .ocean : .emerald }
  let labels = ["Главная", "Проекты", "Сертификат", "Файлы", "Настройки"]
  let icons = [
    "house.fill", "shippingbox.fill", "checkmark.seal.fill", "folder.fill", "gearshape.fill",
  ]
  private let timer = Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()
  var body: some View {
    ZStack {
      LinearGradient(
        colors: [
          Color(red: 6 / 255, green: 10 / 255, blue: 16 / 255),
          Color(red: 11 / 255, green: 18 / 255, blue: 28 / 255),
        ],
        startPoint: .top, endPoint: .bottom
      ).ignoresSafeArea()
      RadialGradient(
        colors: [accent.opacity(0.10), .clear], center: .topLeading, startRadius: 0, endRadius: 330
      ).ignoresSafeArea()
      if particles && !reduceMotion { Particles().ignoresSafeArea() }
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 16) {
          if store.tab != 0 { header }
          switch store.tab {
          case 1: projects
          case 2: credentials
          case 3: files
          case 4: settings
          default: home
          }
        }.padding(.horizontal, 17).padding(.vertical, 18)
      }.id(store.tab).scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { tabs }
        .disabled(store.working && !store.signing)
      if store.working && !store.signing {
        ProgressView("Импорт файла…").padding(26).background(
          .regularMaterial, in: RoundedRectangle(cornerRadius: 24))
      }
    }
    .font(.system(.body, design: .rounded)).tint(accent)
    .onReceive(timer) { _ in store.poll() }
    .fileImporter(isPresented: $store.picker, allowedContentTypes: VelSignImport.types) { result in
      do {
        let url = try result.get()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { store.opened(url) }
      } catch {
        if (error as NSError).code != NSUserCancelledError {
          store.error = error.localizedDescription
        }
      }
    }
    .alert("Пароль сертификата", isPresented: $store.askPassword) {
      SecureField("Пароль P12", text: $password)
      Button("Импортировать") {
        if let url = store.pending { store.load(url, password) }
        password = ""
      }
      Button("Отмена", role: .cancel) {
        password = ""
        store.pending = nil
      }
    } message: {
      Text("Пароль сохранится в связке ключей этого iPhone.")
    }
    .alert(
      "VelSign",
      isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })
    ) {
      Button("Закрыть") { store.error = nil }
    } message: {
      Text(store.error ?? "")
    }
    .confirmationDialog(
      "Удалить копию из VelSign?",
      isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
      titleVisibility: .visible, presenting: deleting
    ) { entry in
      Button("Удалить", role: .destructive) { store.remove(entry) }
      Button("Отмена", role: .cancel) {}
    } message: { entry in
      Text(entry.filename)
    }
  }
  var header: some View {
    HStack {
      Text(labels[store.tab]).font(.system(.largeTitle, design: .rounded).weight(.black))
      Spacer()
      if store.tab != 4 {
        Button {
          store.picker = true
        } label: {
          Image(systemName: "plus").font(.title2.bold()).frame(width: 46, height: 46).background(
            .thinMaterial, in: Circle())
        }.disabled(store.working).accessibilityLabel("Импортировать")
      }
    }
  }
  var tabs: some View {
    HStack(spacing: 0) {
      ForEach(labels.indices, id: \.self) { i in
        let active = store.tab == i
        Button {
          withAnimation(.easeOut(duration: 0.18)) { store.tab = i }
        } label: {
          VStack(spacing: 5) {
            Image(systemName: icons[i]).font(.system(size: 19, weight: .bold))
            Text(labels[i]).font(.system(size: 10, weight: .heavy)).lineLimit(1).minimumScaleFactor(
              0.68)
          }.frame(maxWidth: .infinity).frame(height: 54)
            .foregroundColor(active ? accent : .white.opacity(0.60))
            .background(active ? accent.opacity(0.16) : .clear, in: Capsule())
        }.buttonStyle(.plain)
      }
    }.padding(6).background(.regularMaterial, in: Capsule())
      .overlay(Capsule().strokeBorder(.white.opacity(0.12))).shadow(
        color: .black.opacity(0.4), radius: 16, y: 7
      )
      .padding(.horizontal, 12).padding(.bottom, 5)
  }
}

enum VelSignImport {
  static let extensions = ["p12", "mobileprovision", "ipa", "tipa"]
  static var types: [UTType] {
    var types: [UTType] = [.item, .data, .content, .archive]
    for ext in extensions {
      if let type = UTType(filenameExtension: ext), !types.contains(type) { types.append(type) }
    }
    return types
  }
}
