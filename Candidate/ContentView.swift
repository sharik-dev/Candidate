import SwiftUI

// Notification postée quand l'onglet Navigateur est retappé alors qu'il est déjà actif
extension Notification.Name {
    static let browserGoHome = Notification.Name("com.candidate.browserGoHome")
}

// Delegate UITabBarController : détecte le re-tap sur l'onglet déjà sélectionné.
// Sauvegarde le delegate original de SwiftUI et lui forwarde tous les appels
// pour ne pas casser le binding `selection` du TabView.
private class TabDelegate: NSObject, UITabBarControllerDelegate {
    weak var originalDelegate: UITabBarControllerDelegate?

    func tabBarController(_ tabBarController: UITabBarController,
                          shouldSelect viewController: UIViewController) -> Bool {
        let newIndex = tabBarController.viewControllers?.firstIndex(of: viewController) ?? -1
        if newIndex == tabBarController.selectedIndex && newIndex == 0 {
            NotificationCenter.default.post(name: .browserGoHome, object: nil)
        }
        return originalDelegate?.tabBarController?(tabBarController, shouldSelect: viewController) ?? true
    }

    func tabBarController(_ tabBarController: UITabBarController,
                          didSelect viewController: UIViewController) {
        originalDelegate?.tabBarController?(tabBarController, didSelect: viewController)
    }
}

// Remonte la chaîne des responders depuis l'intérieur du TabView pour trouver
// le UITabBarController géré par SwiftUI et lui installer le delegate.
private struct TabDelegateInstaller: UIViewRepresentable {
    let delegate: UITabBarControllerDelegate

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isHidden = true
        DispatchQueue.main.async {
            var responder: UIResponder? = view
            while let next = responder?.next {
                if let tbc = next as? UITabBarController {
                    tabDelegate.originalDelegate = tbc.delegate
                    tbc.delegate = delegate
                    break
                }
                responder = next
            }
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

private let tabDelegate = TabDelegate()

struct ContentView: View {
    @StateObject private var profile = UserProfile()
    @State private var selectedTab: AppTab = .browser

    private enum AppTab: Hashable {
        case browser
        case profile
        case assistant
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            BrowserView()
                .environmentObject(profile)
                .background(TabDelegateInstaller(delegate: tabDelegate))
                .tabItem {
                    Label("Navigateur", systemImage: "safari")
                }
                .tag(AppTab.browser)

            ProfileView()
                .environmentObject(profile)
                .tabItem {
                    Label("Mon Profil", systemImage: "person.fill")
                }
                .tag(AppTab.profile)

            AIAssistantView()
                .environmentObject(profile)
                .tabItem {
                    Label("Assistant IA", systemImage: "sparkles")
                }
                .tag(AppTab.assistant)
        }
    }
}

#Preview {
    ContentView()
}
