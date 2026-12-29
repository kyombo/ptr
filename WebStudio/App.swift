import SwiftUI
import WebKit

typealias Row = [String: String]
extension Dictionary where Key == String, Value == String {
    subscript(s k: String) -> String {
        get { self[k] ?? "" }
        set { self[k] = newValue }
    }
}
struct Site: Codable, Identifiable {
    var id: UUID? = UUID()
    var f: Row = [:]
    var products: [Row] = []
    var items: [Row] = []
}
final class Store: ObservableObject {
    @Published var sites: [Site] = [] { didSet { save() } }
    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("sites.json")
    init() {
        let src = FileManager.default.fileExists(atPath: url.path) ? url : Bundle.main.url(forResource: "samples", withExtension: "json")
        if let u = src, let d = try? Data(contentsOf: u), var s = try? JSONDecoder().decode([Site].self, from: d) {
            for i in s.indices where s[i].id == nil { s[i].id = UUID() }
            sites = s
        }
    }
    func save() { try? JSONEncoder().encode(sites).write(to: url) }
}

func esc(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: "'", with: "&#39;")
}
func page(_ s: Site) -> String {
    func v(_ k: String) -> String { esc(s.f[s: k]) }
    var bg = "#ffffff", ink = "#111111", ac = "#1e6fd9"
    let t = s.f[s: "theme"]
    let mix = t.dropFirst(4).split(separator: ",").map(String.init)
    if t.hasPrefix("mix:") && mix.count == 3 { bg = mix[0]; ink = mix[1]; ac = mix[2] }
    let named = ["Green": "#1f9d55", "Orange": "#e8730c", "Purple": "#7b4bd8", "Red": "#d33a3a", "Teal": "#0e9aa7", "Gold": "#c9a227", "Rose": "#e0408b"]
    if let c = named[t] { ac = c }
    if ["Dark", "Midnight", "Charcoal"].contains(t) { bg = "#111114"; ink = "#f3f0ea" }
    var h = "<meta name=viewport content='width=device-width,initial-scale=1'>"
    h += "<style>body{margin:0;font-family:-apple-system,sans-serif;background:\(bg);color:\(ink)}section{padding:32px 20px}h1{font-size:42px}em{color:\(ac)}"
    h += ".c{border:1px solid \(ac);border-radius:14px;padding:16px;margin:10px 0}a{display:inline-block;background:\(ac);color:#fff;padding:10px 18px;border-radius:30px;text-decoration:none}</style>"
    var head = v("tagline").isEmpty ? v("site_name") : v("tagline")
    let parts = head.components(separatedBy: "*")
    if parts.count == 3 { head = parts[0] + "<em>" + parts[1] + "</em>" + parts[2] }
    h += "<section><b>\(v("site_name"))</b><h1>\(head)</h1><p>\(v("description"))</p></section>"
    let wa = s.f[s: "whatsapp"].filter(\.isNumber)
    if !s.products.isEmpty {
        h += "<section><h2>Our offer</h2>"
        for p in s.products {
            h += "<div class=c><h3>\(esc(p[s: "name"]))</h3><p>\(esc(p[s: "category"])) · \(v("currency")) \(esc(p[s: "price"]))</p>"
            if !wa.isEmpty { h += "<a href='https://wa.me/\(wa)'>Order on WhatsApp</a>" }
            h += "</div>"
        }
        h += "</section>"
    }
    h += "<section>"
    for i in s.items { h += "<div class=c><b>\(esc(i[s: "title"]))</b><p>\(esc(i[s: "details"]))</p></div>" }
    h += "</section><section><h2>About</h2><p style='white-space:pre-line'>\(v("content"))</p></section>"
    h += "<section><h2>Contact</h2><p>\(v("phone"))<br>\(v("email"))<br>\(v("location"))<br>\(v("hours"))</p></section>"
    return h
}

@main struct WebStudioApp: App {
    @StateObject var store = Store()
    var body: some Scene { WindowGroup { Root().environmentObject(store) } }
}
struct Root: View {
    @AppStorage("password") var saved = "admin123"
    @State var user = ""
    @State var pass = ""
    @State var inside = false
    var body: some View {
        if inside { SiteList() } else {
            Form {
                Section("WEB STUDIO") {
                    TextField("Username", text: $user).textInputAutocapitalization(.never)
                    SecureField("Password", text: $pass)
                    Button("Sign in") { inside = user == "admin" && pass == saved }
                }
            }
        }
    }
}
struct SiteList: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            List {
                ForEach($store.sites) { $s in
                    NavigationLink(s.f[s: "site_name"]) { Editor(site: $s) }
                }
                .onDelete { store.sites.remove(atOffsets: $0) }
            }
            .navigationTitle("Websites")
            .toolbar { Button("New") { store.sites.append(Site(f: ["site_name": "New site", "theme": "Blue", "currency": "UGX"])) } }
        }
    }
}
struct Editor: View {
    @Binding var site: Site
    let keys = ["site_name", "domain", "tagline", "description", "theme", "content", "phone", "whatsapp", "email", "location", "hours", "currency"]
    var body: some View {
        Form {
            Section("Website") {
                ForEach(keys, id: \.self) { k in
                    TextField(k.replacingOccurrences(of: "_", with: " ").capitalized, text: $site.f[s: k], axis: .vertical)
                }
            }
            rows("Products", $site.products, "name", "category", "price")
            rows("Sections", $site.items, "title", "details", nil)
            Section {
                NavigationLink("Preview") { Web(html: page(site)) }
                ShareLink("Share website HTML", item: page(site))
            }
        }
        .navigationTitle(site.f[s: "site_name"])
    }
    func rows(_ title: String, _ list: Binding<[Row]>, _ a: String, _ b: String, _ c: String?) -> some View {
        Section(title) {
            ForEach(list.wrappedValue.indices, id: \.self) { i in
                VStack {
                    TextField(a.capitalized, text: field(list, i, a))
                    TextField(b.capitalized, text: field(list, i, b))
                    if let c = c { TextField(c.capitalized, text: field(list, i, c)) }
                }
            }
            .onDelete { list.wrappedValue.remove(atOffsets: $0) }
            Button("Add") { list.wrappedValue.append(["kind": "feature"]) }
        }
    }
    func field(_ list: Binding<[Row]>, _ i: Int, _ k: String) -> Binding<String> {
        Binding(get: { i < list.wrappedValue.count ? list.wrappedValue[i][s: k] : "" },
                set: { if i < list.wrappedValue.count { list.wrappedValue[i][s: k] = $0 } })
    }
}
struct Web: UIViewRepresentable {
    let html: String
    func makeUIView(context: Context) -> WKWebView { WKWebView() }
    func updateUIView(_ v: WKWebView, context: Context) { v.loadHTMLString(html, baseURL: nil) }
}
