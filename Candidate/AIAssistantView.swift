import SwiftUI

struct AIAssistantView: View {
    @EnvironmentObject var profile: UserProfile
    @StateObject private var llm = LocalLLM.shared

    @State private var selectedCategory: SuggestionCategory = .bio
    @State private var selectedModel: LocalLLM.AvailableModel = .qwen05b
    @State private var generatedText = ""
    @State private var showCopiedToast = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                categoryPicker
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        modelSection
                        if !profile.fullName.isEmpty || !profile.jobTitle.isEmpty {
                            profileSummaryCard
                        }
                        if llm.state.isReady {
                            generateButton
                        }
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
                        .padding(.horizontal, 20).padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.bottom, 20)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    // MARK: - Category picker

    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SuggestionCategory.allCases) { cat in
                    Button {
                        selectedCategory = cat
                        generatedText = ""
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: cat.icon)
                            Text(cat.rawValue).font(.subheadline.weight(.medium))
                        }
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(selectedCategory == cat ? Color.blue : Color(.systemGray6))
                        .foregroundStyle(selectedCategory == cat ? .white : .primary)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal).padding(.vertical, 10)
        }
    }

    // MARK: - Model section

    private var modelSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Status chip
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(llm.state.label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(statusColor)
            }

            if case .downloading = llm.state {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: llm.downloadProgress)
                        .tint(.blue)
                    Text("\(Int(llm.downloadProgress * 100))% téléchargé")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if llm.state == .idle || llm.state == .ready {
                // Model picker
                Menu {
                    ForEach(LocalLLM.AvailableModel.allCases) { model in
                        Button {
                            selectedModel = model
                            generatedText = ""
                        } label: {
                            Label(model.displayName,
                                  systemImage: selectedModel == model ? "checkmark" : "")
                        }
                    }
                } label: {
                    HStack {
                        Image(systemName: "cpu").foregroundStyle(.blue)
                        Text(selectedModel.shortName).font(.subheadline.weight(.medium))
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .foregroundStyle(.primary)

                // Load button
                Button {
                    Task { await llm.load(selectedModel) }
                } label: {
                    Label(
                        llm.state.isReady ? "Changer de modèle" : "Charger le modèle",
                        systemImage: llm.state.isReady ? "arrow.triangle.2.circlepath" : "arrow.down.circle"
                    )
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Color.blue.opacity(0.1))
                    .foregroundStyle(.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }

            if case .error = llm.state {
                Button {
                    Task { await llm.load(selectedModel) }
                } label: {
                    Label("Réessayer", systemImage: "arrow.clockwise")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color.red.opacity(0.08))
                        .foregroundStyle(.red)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .padding(14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var statusColor: Color {
        switch llm.state {
        case .idle:         return .secondary
        case .downloading, .loading: return .orange
        case .ready:        return .green
        case .generating:   return .blue
        case .error:        return .red
        }
    }

    // MARK: - Profile summary

    private var profileSummaryCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Basé sur votre profil", systemImage: "person.crop.circle")
                .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text(profileSummary)
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Generate button

    private var generateButton: some View {
        Button(action: generate) {
            HStack {
                if llm.state == .generating {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "sparkles")
                }
                Text(llm.state == .generating ? "Génération..." : "Générer")
                    .font(.headline)
            }
            .frame(maxWidth: .infinity).padding()
            .background(llm.state == .generating ? Color.blue.opacity(0.6) : Color.blue)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .disabled(llm.state == .generating)
    }

    // MARK: - Result card

    private var resultCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(selectedCategory.rawValue, systemImage: selectedCategory.icon)
                    .font(.headline)
                Spacer()
                Button(action: copyToClipboard) {
                    Label("Copier", systemImage: "doc.on.doc")
                        .font(.subheadline).foregroundStyle(.blue)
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
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Color.green.opacity(0.12))
                        .foregroundStyle(.green)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    // MARK: - Helpers

    private var profileSummary: String {
        [[profile.fullName, profile.jobTitle,
          profile.yearsExperience.isEmpty ? nil : "\(profile.yearsExperience) ans",
          profile.city]
            .compactMap { $0.flatMap { $0.isEmpty ? nil : $0 } }]
            .flatMap { $0 }.joined(separator: " · ")
    }

    private func generate() {
        generatedText = ""
        let system = "Tu es un assistant expert en recrutement. Réponds toujours en français, de façon professionnelle et concise."
        let user = buildUserPrompt()

        Task {
            do {
                try await llm.generate(system: system, user: user) { @MainActor text in
                    generatedText = text
                }
            } catch {
                generatedText = AIEngine.shared.generate(for: selectedCategory, profile: profile)
            }
        }
    }

    private func buildUserPrompt() -> String {
        var ctx = ""
        if !profile.fullName.isEmpty        { ctx += "Nom : \(profile.fullName). " }
        if !profile.jobTitle.isEmpty        { ctx += "Poste : \(profile.jobTitle). " }
        if !profile.yearsExperience.isEmpty { ctx += "Expérience : \(profile.yearsExperience) ans. " }
        if !profile.education.isEmpty       { ctx += "Formation : \(profile.education). " }
        if !profile.skills.isEmpty          { ctx += "Compétences : \(profile.skills). " }
        if !profile.city.isEmpty            { ctx += "Ville : \(profile.city). " }

        switch selectedCategory {
        case .bio:
            return "\(ctx)Rédige une présentation professionnelle concise (3-4 phrases)."
        case .skills:
            return "\(ctx)Liste 8 à 10 compétences clés, une par ligne avec • devant."
        case .coverLetter:
            return "\(ctx)Rédige une lettre de motivation complète (date, formule d'appel, 3 paragraphes, formule de politesse)."
        case .emailApply:
            return "\(ctx)Rédige un email de candidature court avec objet, corps et signature."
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
        case .bio:    profile.bio = generatedText
        case .skills: profile.skills = generatedText
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .init(charactersIn: "• ")) }
            .filter { !$0.isEmpty }.joined(separator: ", ")
        default: break
        }
    }
}

#Preview {
    AIAssistantView().environmentObject(UserProfile())
}
