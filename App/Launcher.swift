import SwiftUI
import UIKit
import AVFoundation

@MainActor @objc(LauncherUI) final class LauncherUI: NSObject {
    private let model: LauncherModel
    @objc let controller: UIViewController

    @objc(initWithAction:) init(action: @escaping (NSDictionary) -> Void) {
        let state = LauncherModel(action: action)
        model = state
        controller = UIHostingController(rootView: Launcher(model: state))
        super.init()
    }

    @objc func applyState(_ state: NSDictionary) { model.apply(state) }
}

@MainActor final class LauncherModel: ObservableObject {
    let action: (NSDictionary) -> Void
    let content: [String: [[String]]]
    @Published var username = ""
    @Published var displayName = ""
    @Published var avatar: UIImage?
    @Published var sound = true
    @Published var locked = false
    @Published var pendingLock = false
    @Published var loading = false
    @Published var codeReady = false
    @Published var notice = ""
    private var noticeTask: Task<Void,Never>?
    private var savedName: String?
    private var savedDisplay: String?
    private var audio: AVAudioPlayer?

    init(action: @escaping (NSDictionary) -> Void) {
        self.action = action
        let url = Bundle.main.url(forResource: "Launcher", withExtension: "json")!
        content = (try? JSONDecoder().decode([String:[[String]]].self, from: Data(contentsOf: url))) ?? [:]
    }
    func send(_ name: String, _ values: [String:Any] = [:]) {
        var payload = values
        payload["action"] = name
        action(payload as NSDictionary)
    }
    func play(_ name: String) {
        guard sound, let url = Bundle.main.url(forResource: name, withExtension: "m4a", subdirectory: "Audio") else { return }
        audio = try? AVAudioPlayer(contentsOf: url)
        audio?.volume = name == "intro" ? 0.45 : 0.3
        audio?.play()
    }
    func apply(_ state: NSDictionary) {
        if let enabled = state["sound"] as? Bool {
            sound = enabled
            if !enabled { audio?.stop() }
        }
        if let enabled = state["lock"] as? Bool { locked = enabled; pendingLock = false }
        if let value = state["loading"] as? Bool { loading = value }
        if let value = state["donationCodeReady"] as? Bool { codeReady = value }
        if let text = state["notice"] as? String {
            noticeTask?.cancel()
            notice = text
            noticeTask = Task {
                try? await Task.sleep(nanoseconds: 3_600_000_000)
                if !Task.isCancelled { notice = "" }
            }
        }
        if let profile = state["profile"] as? [String:String] {
            if savedName != profile["username"] { savedName = profile["username"]; username = savedName ?? "" }
            if savedDisplay != profile["displayName"] { savedDisplay = profile["displayName"]; displayName = savedDisplay ?? "" }
            avatar = profile["avatar"]?.split(separator: ",").last.flatMap { Data(base64Encoded: String($0)) }.flatMap(UIImage.init(data:))
        }
    }
}

private enum Page: String, CaseIterable {
    case home = "Beranda", shop = "Shop", gacha = "Gacha", maps = "Maps", rules = "Rules", guide = "Cara Main", help = "FAQ", settings = "Pengaturan", social = "Social", player = "Profil"
    var icon: String {
        switch self {
        case .social: return "bubble.left.and.bubble.right"
        case .player: return "person.crop.circle"
        case .home: return "house"
        case .shop: return "bag"
        case .gacha: return "gift"
        case .maps: return "map"
        case .rules: return "shield"
        case .guide: return "book"
        case .help: return "questionmark.circle"
        case .settings: return "slider.horizontal.3"
        }
    }
}

private struct GlassPreference: EnvironmentKey { static let defaultValue = true }
private extension EnvironmentValues {
    var launcherGlass: Bool {
        get { self[GlassPreference.self] }
        set { self[GlassPreference.self] = newValue }
    }
}
private struct PanelStyle<S: InsettableShape>: ViewModifier {
    @Environment(\.launcherGlass) var enabled
    let shape: S
    @ViewBuilder func body(content: Content) -> some View {
        if !enabled { content.background(.background,in:shape) }
        else if #available(iOS 26.0, *) { content.glassEffect(.regular,in:shape) }
        else { content.background(.regularMaterial,in:shape) }
    }
}
private extension View {
    @ViewBuilder func materialPanel<S: InsettableShape>(_ shape: S) -> some View {
        modifier(PanelStyle(shape:shape))
    }
    @ViewBuilder func actionStyle(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if prominent { self.buttonStyle(.glassProminent) } else { self.buttonStyle(.glass).tint(.primary) }
        } else {
            if prominent { self.buttonStyle(.borderedProminent) } else { self.buttonStyle(.bordered).tint(.primary) }
        }
    }
}

private enum Artwork {
    static let vinewood = image("Vinewood", "jpg")
    static let brand = image("BrandLandscape", "jpg")
    static let mark = image("AppIcon60@2x", "png")

    private static func image(_ name: String, _ ext: String) -> UIImage {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext),
              let image = UIImage(contentsOfFile: url.path) else { return UIImage() }
        return image
    }
}

private let signal = Color(red: 0.9, green: 0.16, blue: 0.24)
private struct Launcher: View {
    @ObservedObject var model: LauncherModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scene
    @AppStorage("launcher.language") private var language = "id"
    @AppStorage("notify.news") private var notifyNews = true
    @AppStorage("notify.events") private var notifyEvents = true
    @AppStorage("notify.maintenance") private var notifyMaintenance = true
    @AppStorage("notify.whitelist") private var notifyWhitelist = true
    @AppStorage("launcher.theme") private var theme = "Gelap"
    @AppStorage("launcher.haptics") private var haptics = true
    @AppStorage("launcher.glass") private var glass = true
    @AppStorage("launcher.dim") private var dim = 0.64
    @State private var page: Page = .home
    @State private var history: [Page] = []
    @State private var intro = true
    @State private var toast = false
    @State private var donate = false
    @State private var whitelistTask: Task<Void,Never>?
    @State private var category = "Semua"
    @State private var query = ""
    @State private var mapCommand = AtlasCommand()
    @State private var importedMap: UIImage?
    @State private var importMap = false
    private var motion: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.26) }
    private let capsule = Capsule()
    private let panel = RoundedRectangle(cornerRadius: 20, style: .continuous)

    var body: some View {
        ZStack {
            backdrop
            if !intro {
                HStack(spacing: 18) {
                    sidebar
                    VStack(alignment: .leading, spacing: 8) {
                        header
                        Group {
                            switch page {
                            case .home: home
                            case .maps: atlas
                            case .shop: shop
                            case .gacha: gacha
                            case .settings: settings
                            case .social,.player: CommunityPane(profile: page == .player, model:model)
                            case .rules,.guide,.help: reading
                            }
                        }
                        .id(page)
                        .frame(maxWidth: .infinity,maxHeight: .infinity,alignment: .topLeading)
                        .transition(.opacity)
                    }
                }
                .padding(.horizontal,10).padding(.vertical,6)
            }
            if intro { Opening(reduced: reduceMotion) }
        }
        .preferredColorScheme(theme == "Sistem" ? nil : (theme == "Terang" ? .light : .dark))
        .environment(\.locale, Locale(identifier: language))
        .environment(\.launcherGlass, glass)
        .tint(signal)
        .overlay(alignment: .topTrailing) {
            if toast || !model.notice.isEmpty {
                Label(toast ? "Terima kasih sudah memilih 5IVEINDO!" : model.notice,
                      systemImage: toast ? "checkmark.circle" : "info.circle")
                    .font(.subheadline.weight(.medium)).padding(.horizontal,18).padding(.vertical,12)
                    .materialPanel(capsule).padding(10)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .accessibilityAddTraits(.isStaticText)
            }
        }
        .alert("Dukung project ini", isPresented: $donate) {
            Button("Nanti",role: .cancel) {}
            Button("Donasi") { model.send("donate") }
        } message: {
            Text("Donasi bersifat sukarela dan tidak memengaruhi akses whitelist." +
                 (model.codeReady ? " Tempel kode yang disalin ke kolom pesan Bagibagi." : ""))
        }
        .sheet(isPresented: $importMap) { MapPicker(image: $importedMap) }
        .task {
            #if targetEnvironment(simulator)
            if ProcessInfo.processInfo.environment["FIVEINDO_PREVIEW_PAGE"] == "Dukungan" {
                intro = false
                whitelist()
                return
            }
            if let testPage = ProcessInfo.processInfo.environment["FIVEINDO_PREVIEW_PAGE"],
               let destination = Page(rawValue: testPage) {
                page = destination
                intro = false
                return
            }
            #endif
            if !reduceMotion {
                model.play("intro")
                try? await Task.sleep(nanoseconds: 4_650_000_000)
            }
            guard !Task.isCancelled else { return }
            withAnimation(motion) { intro = false }
        }
        .onChange(of: scene) { phase in
            if phase == .background { whitelistTask?.cancel(); toast = false; donate = false }
        }
    }
    private var backdrop: some View {
        GeometryReader { geo in
            ZStack {
                Image(uiImage: Artwork.vinewood).resizable().scaledToFill()
                if !reduceMotion { CityBackdrop(active: scene == .active && !intro) }
                Rectangle().fill(.background).opacity(dim)
                LinearGradient(colors:[Color.black.opacity(0.16),.clear],startPoint:.leading,endPoint:.trailing)
            }.frame(width:geo.size.width,height:geo.size.height).clipped()
        }.ignoresSafeArea()
    }
    private func open(_ next: Page, remember: Bool = true) {
        guard next != page else { return }
        if remember { history.append(page) }
        if haptics { UISelectionFeedbackGenerator().selectionChanged() }
        model.play(remember ? "confirm" : "back")
        withAnimation(motion) { page = next }
    }
    private func railIcon(_ destination: Page) -> some View {
        Button { open(destination) } label: {
            Image(systemName: destination.icon).font(.system(size:19,weight:.medium))
                .frame(width:44,height:44)
                .background(page == destination ? .white.opacity(0.18) : .clear, in: Circle())
        }.buttonStyle(.plain).accessibilityLabel(destination.rawValue)
         .accessibilityAddTraits(page == destination ? .isSelected : [])
    }
    private var sidebar: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing:2) {
                ForEach([Page.home,.social,.shop,.gacha,.maps], id: \.self) { railIcon($0) }
                Divider().frame(width:24)
                more
                railIcon(.settings)
            }
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing:2) {
                    ForEach([Page.home,.social,.shop,.gacha,.maps], id: \.self) { railIcon($0) }
                    more
                    railIcon(.settings)
                }
            }
        }.padding(4).frame(width:54).fixedSize(horizontal:true,vertical:false)
         .materialPanel(RoundedRectangle(cornerRadius:27,style:.continuous))
    }
    private var more: some View {
        Menu {
            ForEach([Page.rules,.guide,.help],id:\.self) { dest in
                Button { open(dest) } label: { Label(dest.rawValue,systemImage:dest.icon) }
            }
        } label: {
            Image(systemName:"ellipsis").frame(width:44,height:44)
                .background([Page.rules,.guide,.help].contains(page) ? .white.opacity(0.18) : .clear,in:Circle())
        }.tint(.primary).accessibilityLabel("Panduan dan bantuan")
    }
    private var header: some View {
        HStack(spacing:10) {
            if !history.isEmpty {
                Button { if let prev = history.popLast() { open(prev,remember:false) } } label: {
                    Image(systemName:"chevron.left").frame(minWidth:26,minHeight:28)
                }.actionStyle().accessibilityLabel("Kembali")
            }
            if page == .home {
                Image(uiImage: Artwork.mark).resizable().frame(width:30,height:30).clipShape(RoundedRectangle(cornerRadius:8))
                Text("5IVEINDO").font(.subheadline.weight(.bold)).tracking(1.6)
            } else { Text(page.rawValue).font(.title2.weight(.semibold)) }
            Spacer()
            Button { open(.player) } label: {
                if let image = model.avatar { Image(uiImage:image).resizable().scaledToFill().frame(width:32,height:32).clipShape(Circle()) }
                else { Image(systemName:"person.crop.circle").font(.title3).frame(width:32,height:32) }
            }.actionStyle().accessibilityLabel("Profil")
        }.frame(minHeight:44)
    }
    private var home: some View {
        VStack(alignment:.leading,spacing:12) {
            Spacer(minLength:0)
            Text("LOS SANTOS  /  INDONESIA").font(.caption.weight(.semibold)).tracking(2.0)
            Text("5IVEINDO Roleplay").font(.system(size:42,weight:.bold,design:.rounded)).lineLimit(2).minimumScaleFactor(0.72)
            HStack(spacing:10) {
                Button { whitelist() } label: { Label("Whitelist",systemImage:"checkmark.shield").padding(.horizontal,8).frame(minHeight:38) }
                    .actionStyle(prominent:true).disabled(toast)
                Button { open(.maps) } label: { Label("Buka peta",systemImage:"map").frame(minHeight:38) }.actionStyle()
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomLeading).padding(.bottom,14)
    }
    private func whitelist() {
        guard !toast else { return }
        model.play("confirm"); model.send("whitelist")
        withAnimation(motion) { toast = true }
        whitelistTask = Task {
            try? await Task.sleep(nanoseconds: 1_650_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(motion) { toast = false }
            donate = true
        }
    }
    private var atlas: some View {
        ZStack(alignment:.topTrailing) {
            AtlasView(command:mapCommand,image:importedMap)
                .accessibilityLabel("Peta GTA V, Los Santos dan Blaine County")
            VStack(spacing:5) {
                ForEach([("plus","Perbesar"),("minus","Perkecil"),("arrow.up.left.and.arrow.down.right","Seluruh peta")],id:\.0) { item in
                    Button { mapCommand = AtlasCommand(action:item.0) } label: { Image(systemName:item.0).frame(width:32,height:30) }
                        .actionStyle().accessibilityLabel(item.1)
                }
                Menu {
                    Button("Pilih peta dari Galeri") { importMap = true }
                    if importedMap != nil { Button("Gunakan atlas GTA V") { importedMap = nil } }
                } label: { Image(systemName:"ellipsis").frame(width:32,height:30) }.actionStyle().accessibilityLabel("Pilihan peta")
            }.padding(8)
        }.overlay(alignment:.bottomLeading) {
            Text(importedMap == nil ? "Atlas GTA V  ·  Zslash / Martin Flodén" : "Peta dari Galeri")
                .font(.caption2).padding(.horizontal,9).padding(.vertical,5).background(.regularMaterial,in:capsule).padding(8)
        }.clipShape(panel)
    }

    private func heading(_ s:String) -> some View { Text(s).font(.headline).frame(maxWidth:.infinity,alignment:.leading) }
    private var shop: some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Menu {
                    ForEach(["Semua","Kendaraan","Senjata","Limited","Special"],id:\.self) { name in Button(name) { category = name } }
                } label: { Label(category,systemImage:"line.3.horizontal.decrease").padding(4) }.actionStyle()
                HStack { Image(systemName:"magnifyingglass"); TextField("Cari item atau DLC",text:$query).autocorrectionDisabled() }
                    .padding(.horizontal,14).padding(.vertical,8).background(.thinMaterial,in:capsule)
            }
            ScrollView {
                let items = (model.content["shop"] ?? []).filter { row in
                    (category == "Semua" || row.dropFirst().contains(category)) &&
                    (query.isEmpty || row.joined(separator:" ").localizedCaseInsensitiveContains(query))
                }
                if items.isEmpty { Text("Tidak ada item yang cocok.").foregroundStyle(.secondary).padding() }
                LazyVGrid(columns:[GridItem(.adaptive(minimum:175),spacing:12)],spacing:12) {
                    ForEach(items,id:\.self) { row in
                        VStack(alignment:.leading,spacing:9) {
                            HStack { Image(systemName:"lock"); Spacer(); Text("Segera hadir").font(.caption2) }.foregroundStyle(.secondary)
                            Text(row[0]).font(.headline)
                            Text(row[2] + " · " + row[3]).font(.caption).foregroundStyle(.secondary)
                            Text("(-)").font(.caption.monospacedDigit())
                        }.padding(15).frame(maxWidth:.infinity,minHeight:112,alignment:.topLeading)
                         .materialPanel(panel)
                    }
                }
            }
        }
    }
    private var gacha: some View {
        VStack(spacing:12) {
            Image(systemName:"gift").font(.system(size:40,weight:.light))
            Text("Peti hadiah").font(.title2.bold())
            Label("Segera hadir",systemImage:"lock").font(.subheadline).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    private var reading: some View {
        let key = page == .rules ? "rules" : (page == .guide ? "guide" : "help")
        return ScrollView {
            VStack(alignment:.leading,spacing:16) {
                ForEach(model.content[key] ?? [],id:\.self) { row in
                    if page == .help {
                        DisclosureGroup(row[0]) { Text(row[1]).foregroundStyle(.secondary).padding(.top,6) }
                    } else {
                        heading(row[0])
                        Text(row[1]).foregroundStyle(.secondary)
                    }
                    Divider()
                }
                if page == .guide {
                    HStack {
                        Button("Salin alamat") { model.send("copy") }.actionStyle()
                        Button("Siapkan sesi GTA") { model.send("prepare") }.actionStyle(prominent:true).disabled(model.loading)
                    }
                } else if page == .rules {
                    Button("Referensi aturan iMe Roleplay") { model.send("rules") }.actionStyle()
                }
            }.frame(maxWidth:760,alignment:.leading).padding(12)
        }
    }
    private var settings: some View {
        ScrollView {
            ViewThatFits(in:.horizontal) {
                HStack(alignment:.top,spacing:20) { profile.frame(minWidth:222); preferences.frame(minWidth:210) }
                VStack(spacing:18) { profile; preferences }
            }.padding(.horizontal,4).padding(.bottom,12)
        }.scrollDismissesKeyboard(.interactively)
    }
    private var profile: some View {
        VStack(alignment:.leading,spacing:10) {
            heading(language == "en" ? "Account & profile" : "Akun & profil")
            Text(model.codeReady ? (language == "en" ? "Whitelist request recorded" : "Permintaan whitelist tercatat") : (language == "en" ? "Whitelist pending confirmation" : "Whitelist menunggu konfirmasi"))
                .font(.caption).foregroundStyle(.secondary)
            Button("Buka profil Social") { open(.player) }
            Text("Profil launcher di perangkat").font(.caption)
            Button { model.send("avatar") } label: { Label("Pilih foto dari Galeri",systemImage:"photo") }.actionStyle()
            TextField("Username",text:$model.username).textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder)
            TextField("Nama tampilan",text:$model.displayName).textFieldStyle(.roundedBorder)
            Text("Username berisi 3–24 huruf, angka, atau garis bawah.").font(.caption).foregroundStyle(.secondary)
            Button("Simpan profil") { model.send("profile",["username":model.username,"displayName":model.displayName]) }.actionStyle(prominent:true)
        }.padding(16).frame(maxWidth:.infinity,alignment:.leading).materialPanel(panel)
    }
    private var preferences: some View {
        VStack(alignment:.leading,spacing:12) {
            heading(language == "en" ? "Notifications" : "Notifikasi")
            DisclosureGroup("Kategori notifikasi") {
                Toggle("Pengumuman server",isOn:$notifyNews)
                Toggle("Maintenance & restart",isOn:$notifyMaintenance)
                Toggle("Event & giveaway",isOn:$notifyEvents)
                Toggle("Status whitelist",isOn:$notifyWhitelist)
                Text("Preferensi tersimpan di perangkat. Pengiriman push belum diaktifkan.").font(.caption)
            }
            Divider()
            heading(language == "en" ? "Appearance" : "Tampilan & personalisasi")
            Picker("Bahasa",selection:$language) { Text("Indonesia").tag("id"); Text("English").tag("en") }
            Picker("Tema", selection:$theme) { ForEach(["Gelap","Terang","Sistem"],id:\.self) { Text(LocalizedStringKey($0)).tag($0) } }.pickerStyle(.segmented)
            Toggle("Liquid Glass pada panel",isOn:$glass)
            Text("Redupkan latar").font(.caption)
            Slider(value:$dim,in:0.25...0.92)
            Toggle("Respons haptik",isOn:$haptics)
            Toggle("Bunyi antarmuka",isOn:Binding(get:{model.sound},set:{model.apply(["sound":$0]);model.send("sound",["enabled":$0])}))
            Divider()
            heading(language == "en" ? "Privacy & security" : "Privasi & keamanan")
            Toggle("Kunci aplikasi",isOn:Binding(get:{model.locked},set:{model.pendingLock = true;model.send("lock",["enabled":$0])})).disabled(model.pendingLock)
            Divider()
            DisclosureGroup("Data aplikasi") {
                Text("Profil launcher dan preferensi disimpan di perangkat. Pesan, klip, dan pengikut disimpan di layanan Social. Untuk menghapus akun Social, buka Profil → Keamanan akun.")
                    .font(.caption)
            }
            heading(language == "en" ? "About 5IVEINDO" : "Tentang 5IVEINDO")
            Text("Versi " + (Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "—") + " · Build " + (Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "—")).font(.caption)
            Button("Bantuan dan dukungan") { open(.help) }
            DisclosureGroup("Changelog") { Text("0.6 · Social, profil pemain, video latar tanpa suara, dan tema aplikasi.").font(.caption) }
            Link("Periksa pembaruan", destination: URL(string:"https://github.com/drmacze/5IVEINDO/releases")!)
            Link("Laporkan bug", destination: URL(string:"https://github.com/drmacze/5IVEINDO/issues")!)
            Text("5IVEINDO · GTA V IOS Indonesia").font(.caption)
            Button("Atur manifest paket RP") { model.send("manifest") }.actionStyle().disabled(model.loading)
        }.padding(16).frame(maxWidth:.infinity,alignment:.leading).materialPanel(panel)
    }
}

private struct Opening: View {
    let reduced: Bool
    @State private var shining = false
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                Image(uiImage: Artwork.brand).resizable().scaledToFit()
                    .frame(maxWidth:geo.size.width*0.68,maxHeight:geo.size.height*0.68)
                    .overlay {
                        LinearGradient(colors:[.clear,.white.opacity(0.33),.clear], startPoint:.leading,endPoint:.trailing)
                            .frame(width:geo.size.width*0.12)
                            .rotationEffect(.degrees(18)).offset(x:(shining ? 1 : -1)*geo.size.width*0.42)
                            .blendMode(.screen).allowsHitTesting(false)
                    }.clipped()
            }.frame(width:geo.size.width,height:geo.size.height)
        }.ignoresSafeArea().onAppear {
            if !reduced { withAnimation(.easeInOut(duration:2.8).delay(0.55)) { shining = true } }
        }
    }
}
