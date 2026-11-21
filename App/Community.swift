import SwiftUI
import AVFoundation
import WebKit

final class CityScreen: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private let queue = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    override init(frame: CGRect) {
        super.init(frame: frame)
        guard let url = Bundle.main.url(forResource: "City", withExtension: "mp4"),
              let surface = layer as? AVPlayerLayer else { return }
        surface.videoGravity = .resizeAspectFill
        queue.isMuted = true
        surface.player = queue
        looper = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(url: url))
    }
    required init?(coder: NSCoder) { nil }
    func setPlaying(_ active: Bool) { if active { queue.play() } else { queue.pause() } }
}
struct CityBackdrop: UIViewRepresentable {
    let active: Bool
    func makeUIView(context: Context) -> CityScreen { CityScreen(frame: .zero) }
    func updateUIView(_ view: CityScreen, context: Context) { view.setPlaying(active) }
    static func dismantleUIView(_ view: CityScreen, coordinator: ()) { view.setPlaying(false) }
}

struct CommunityPane: View {
    let profile: Bool
    @ObservedObject var model: LauncherModel
    @State private var failed = false
    @State private var attempt = 0
    private var url: URL? {
        guard let base = Bundle.main.object(forInfoDictionaryKey: "FiveIndoStatsURL") as? String,
              var parts = URLComponents(string: base), parts.scheme == "https", parts.host != nil else { return nil }
        parts.path = parts.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).isEmpty ? "/social" : parts.path + "/social"
        parts.fragment = profile ? "profile" : nil
        return parts.url
    }
    var body: some View {
        Group {
            if let url, !failed {
                CommunityWeb(url: url, failed: $failed).id(attempt)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    if profile {
                        HStack {
                            if let image = model.avatar { Image(uiImage: image).resizable().scaledToFill().frame(width: 44,height: 44).clipShape(Circle()) }
                            Text(model.displayName.isEmpty ? "Profil pemain" : model.displayName).font(.title2.bold())
                        }
                        Text("Waktu bermain · Menunggu data sesi game")
                        Text("Pengikut dan mengikuti tersedia setelah akun Social tersambung.")
                    } else { Label("Social",systemImage:"bubble.left.and.bubble.right").font(.title2.bold()) }
                    Text(url == nil ? "Alamat layanan Social belum diatur untuk build ini." : "Layanan Social belum dapat dijangkau.").foregroundStyle(.secondary)
                    if url != nil { Button("Coba lagi") { attempt += 1; failed = false } }
                }.padding(20).frame(maxWidth:.infinity,alignment:.leading)
                 .background(.regularMaterial,in:RoundedRectangle(cornerRadius:18))
            }
        }
    }
}
private struct CommunityWeb: UIViewRepresentable {
    let url: URL
    @Binding var failed: Bool
    func makeCoordinator() -> Delegate { Delegate(self) }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let web = WKWebView(frame:.zero, configuration:config)
        web.navigationDelegate = context.coordinator
        web.load(URLRequest(url:url))
        return web
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
    class Delegate: NSObject, WKNavigationDelegate, WKUIDelegate {
        let owner: CommunityWeb
        init(_ owner: CommunityWeb) { self.owner = owner }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled { owner.failed = true }
        }
        func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy)->Void) {
            if response.isForMainFrame, let http = response.response as? HTTPURLResponse, http.statusCode != 200 { owner.failed = true; decisionHandler(.cancel) } else { decisionHandler(.allow) }
        }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy)->Void) {
            let target = action.request.url
            let allowed = target?.scheme == "https" && target?.host == owner.url.host && target?.port == owner.url.port
            decisionHandler(allowed ? .allow : .cancel)
        }
    }
}
