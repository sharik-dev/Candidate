import SwiftUI

struct ContentView: View {
    @StateObject private var profile = UserProfile()

    var body: some View {
        TabView {
            BrowserView()
                .tabItem {
                    Label("Navigateur", systemImage: "safari")
                }

            ProfileView()
                .environmentObject(profile)
                .tabItem {
                    Label("Mon Profil", systemImage: "person.fill")
                }

            AIAssistantView()
                .environmentObject(profile)
                .tabItem {
                    Label("Assistant IA", systemImage: "sparkles")
                }
        }
    }
}

#Preview {
    ContentView()
}
