import SwiftUI
import WebKit
import SafariServices

struct JobSite: Identifiable {
    let id = UUID()
    let name: String
    let url: URL
    let emoji: String
    let color: Color
}

private let jobSites: [JobSite] = [
    JobSite(name: "LinkedIn",       url: URL(string: "https://www.linkedin.com/jobs")!,      emoji: "💼", color: .blue),
    JobSite(name: "Indeed",         url: URL(string: "https://fr.indeed.com")!,              emoji: "🔍", color: Color(red: 0.08, green: 0.42, blue: 0.76)),
    JobSite(name: "France Travail", url: URL(string: "https://www.francetravail.fr")!,       emoji: "🏛️", color: .indigo),
    JobSite(name: "WTTJ",           url: URL(string: "https://www.welcometothejungle.com")!, emoji: "🌿", color: .green),
    JobSite(name: "Cadremploi",     url: URL(string: "https://www.cadremploi.fr")!,          emoji: "📋", color: .orange),
    JobSite(name: "Monster",        url: URL(string: "https://www.monster.fr")!,             emoji: "👾", color: .purple),
    JobSite(name: "APEC",           url: URL(string: "https://www.apec.fr")!,                emoji: "⭐", color: .blue),
    JobSite(name: "Glassdoor",      url: URL(string: "https://www.glassdoor.fr")!,           emoji: "🚪", color: Color(red: 0.07, green: 0.6, blue: 0.4)),
    JobSite(name: "Hellowork",      url: URL(string: "https://www.hellowork.com")!,          emoji: "👋", color: .teal),
]

class BrowserViewModel: ObservableObject {
    @Published var displayURL: String = ""
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var showingHome = true

    weak var webView: WKWebView?

    func load(_ input: String) {
        let trimmed = input.trimmingCharacters(in: .whitespaces)
        let url: URL

        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://"),
           let u = URL(string: trimmed) {
            url = u
        } else if !trimmed.contains(" "), trimmed.contains("."),
                  let u = URL(string: "https://\(trimmed)") {
            url = u
        } else {
            let q = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
            url = URL(string: "https://www.google.com/search?q=\(q)")!
        }

        showingHome = false
        webView?.load(URLRequest(url: url))
    }

    func goBack() {
        if webView?.canGoBack == true {
            webView?.goBack()
        } else {
            showingHome = true
            displayURL = ""
        }
    }

    func goForward() { webView?.goForward() }
    func reload() { webView?.reload() }
    func goHome() { showingHome = true }
}

struct WebViewRepresentable: UIViewRepresentable {
    @ObservedObject var viewModel: BrowserViewModel

    func makeCoordinator() -> Coordinator { Coordinator(viewModel: viewModel) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let safariUA = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = safariUA
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        viewModel.webView = webView
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let viewModel: BrowserViewModel
        init(viewModel: BrowserViewModel) { self.viewModel = viewModel }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation _: WKNavigation!) {
            DispatchQueue.main.async { self.viewModel.isLoading = true }
        }

        func webView(_ webView: WKWebView, didFinish _: WKNavigation!) {
            DispatchQueue.main.async {
                self.viewModel.isLoading = false
                self.viewModel.canGoBack = webView.canGoBack
                self.viewModel.canGoForward = webView.canGoForward
                self.viewModel.displayURL = webView.url?.absoluteString ?? ""
            }
        }

        func webView(_ webView: WKWebView, didFail _: WKNavigation!, withError _: Error) {
            DispatchQueue.main.async { self.viewModel.isLoading = false }
        }

        // Gère les liens target="_blank" et window.open() — sans ça les redirections
        // vers les formulaires d'entreprise sont silencieusement ignorées.
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                DispatchQueue.main.async {
                    self.viewModel.showingHome = false
                }
                webView.load(URLRequest(url: url))
            }
            return nil
        }
    }
}

struct BrowserView: View {
    @StateObject private var viewModel = BrowserViewModel()
    @State private var searchText = ""
    @FocusState private var isSearchFocused: Bool

    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()

            ZStack {
                // WKWebView toujours dans la hiérarchie pour être initialisé
                // avant qu'on appelle webView?.load() — sinon page blanche.
                WebViewRepresentable(viewModel: viewModel)

                if viewModel.showingHome {
                    homePage
                        .background(Color(.systemBackground))
                }
            }
        }
        .onChange(of: viewModel.displayURL) { _, newURL in
            if !isSearchFocused { searchText = newURL }
        }
        .onChange(of: viewModel.showingHome) { _, isHome in
            if isHome { searchText = "" }
        }
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack(spacing: 6) {
            if !viewModel.showingHome {
                Button { viewModel.goBack() } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 32, height: 32).contentShape(Rectangle())
                }
                .foregroundStyle(viewModel.canGoBack || !viewModel.showingHome ? .blue : .secondary)

                Button { viewModel.goForward() } label: {
                    Image(systemName: "chevron.right")
                        .frame(width: 32, height: 32).contentShape(Rectangle())
                }
                .disabled(!viewModel.canGoForward)
                .foregroundStyle(viewModel.canGoForward ? .blue : .secondary)
            }

            HStack(spacing: 8) {
                Group {
                    if viewModel.isLoading {
                        ProgressView().scaleEffect(0.7)
                    } else {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary).font(.caption)
                    }
                }
                .frame(width: 16)

                TextField("Rechercher ou entrer une adresse", text: $searchText)
                    .focused($isSearchFocused)
                    .keyboardType(.webSearch)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.go)
                    .onSubmit {
                        viewModel.load(searchText)
                        isSearchFocused = false
                    }

                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 10))

            if isSearchFocused {
                Button("Annuler") {
                    isSearchFocused = false
                    searchText = viewModel.showingHome ? "" : viewModel.displayURL
                }
                .foregroundStyle(.blue)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else if !viewModel.showingHome {
                Button { viewModel.reload() } label: {
                    Image(systemName: "arrow.clockwise")
                        .frame(width: 32, height: 32).contentShape(Rectangle())
                }
                .foregroundStyle(.blue)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isSearchFocused)
        .animation(.easeInOut(duration: 0.2), value: viewModel.showingHome)
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(Color(.systemBackground))
    }

    // MARK: - Home page

    private var homePage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Sites d'emploi")
                    .font(.headline)
                    .padding(.top, 4)

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(jobSites) { site in
                        Button {
                            searchText = site.url.absoluteString
                            viewModel.load(site.url.absoluteString)
                        } label: {
                            VStack(spacing: 8) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(site.color.opacity(0.12))
                                        .frame(width: 54, height: 54)
                                    Text(site.emoji).font(.title2)
                                }
                                Text(site.name)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
    }
}

#Preview {
    BrowserView()
}
