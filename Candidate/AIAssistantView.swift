import SwiftUI

struct AIAssistantView: View {
    @EnvironmentObject var profile: UserProfile
    @State private var selectedCategory: SuggestionCategory = .bio
    @State private var generatedText = ""
    @State private var isGenerating = false
    @State private var showCopiedToast = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !profile.isComplete {
                    incompleteProfileBanner
                }

                categoryPicker

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !profile.fullName.isEmpty || !profile.jobTitle.isEmpty {
                            profileSummaryCard
                        }

                        generateButton

                        if !generatedText.isEmpty {
                            resultCard
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Assistant IA")
            .overlay(alignment: .bottom) {
                if showCopiedToast {
                    Text("Copié !")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.bottom, 20)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    private var incompleteProfileBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text("Complétez votre profil pour de meilleures suggestions")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.orange.opacity(0.1))
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SuggestionCategory.allCases) { category in
                    Button {
                        selectedCategory = category
                        generatedText = ""
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: category.icon)
                            Text(category.rawValue)
                                .font(.subheadline.weight(.medium))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(selectedCategory == category ? Color.blue : Color(.systemGray6))
                        .foregroundStyle(selectedCategory == category ? .white : .primary)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
    }

    private var profileSummaryCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Basé sur votre profil", systemImage: "person.crop.circle")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            Text(profileSummary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var generateButton: some View {
        Button(action: generate) {
            HStack {
                if isGenerating {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "sparkles")
                }
                Text(isGenerating ? "Génération en cours..." : "Générer avec l'IA")
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(isGenerating ? Color.blue.opacity(0.6) : Color.blue)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .disabled(isGenerating)
        .animation(.easeInOut(duration: 0.2), value: isGenerating)
    }

    private var resultCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(selectedCategory.rawValue, systemImage: selectedCategory.icon)
                    .font(.headline)
                Spacer()
                Button(action: copyToClipboard) {
                    Label("Copier", systemImage: "doc.on.doc")
                        .font(.subheadline)
                        .foregroundStyle(.blue)
                }
            }

            Text(generatedText)
                .font(.body)
                .textSelection(.enabled)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            if selectedCategory == .bio || selectedCategory == .skills {
                Button(action: applyToProfile) {
                    Label("Appliquer au profil", systemImage: "arrow.down.circle.fill")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.green.opacity(0.12))
                        .foregroundStyle(.green)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private var profileSummary: String {
        var parts: [String] = []
        if !profile.fullName.isEmpty { parts.append(profile.fullName) }
        if !profile.jobTitle.isEmpty { parts.append(profile.jobTitle) }
        if !profile.yearsExperience.isEmpty { parts.append("\(profile.yearsExperience) ans d'exp.") }
        if !profile.city.isEmpty { parts.append(profile.city) }
        return parts.joined(separator: " · ")
    }

    private func generate() {
        isGenerating = true
        DispatchQueue.global(qos: .userInitiated).async {
            let result = AIEngine.shared.generate(for: selectedCategory, profile: profile)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                generatedText = result
                isGenerating = false
            }
        }
    }

    private func copyToClipboard() {
        UIPasteboard.general.string = generatedText
        withAnimation { showCopiedToast = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { showCopiedToast = false }
        }
    }

    private func applyToProfile() {
        switch selectedCategory {
        case .bio: profile.bio = generatedText
        case .skills: profile.skills = generatedText
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .init(charactersIn: "• ")) }
            .joined(separator: ", ")
        default: break
        }
    }
}

#Preview {
    AIAssistantView()
        .environmentObject(UserProfile())
}
