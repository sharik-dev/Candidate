import SwiftUI

// MARK: - Modèles

struct FieldContext: Codable {
    let type: String
    let name: String
    let placeholder: String
    let label: String
    let isMultiline: Bool

    var displayLabel: String {
        [label, placeholder, name].first { !$0.isEmpty } ?? "Champ"
    }

    var isLongText: Bool {
        if isMultiline { return true }
        let ctx = "\(name) \(label) \(placeholder)".lowercased()
        return ctx.contains("letter") || ctx.contains("lettre") ||
               ctx.contains("motiv") || ctx.contains("summary") ||
               ctx.contains("cover") || ctx.contains("about") ||
               ctx.contains("présent") || ctx.contains("bio")
    }
}

struct QuickSuggestion: Identifiable {
    let id = UUID()
    let label: String
    let value: String
    let icon: String
}

// MARK: - Logique RAG

enum ProfileAutoFill {

    /// Sélectionne les données du profil les plus pertinentes pour le champ focalisé.
    static func suggestions(for field: FieldContext, profile: UserProfile) -> [QuickSuggestion] {
        let ctx = "\(field.label) \(field.name) \(field.placeholder) \(field.type)".lowercased()
        var results: [QuickSuggestion] = []

        func add(_ label: String, _ value: String, _ icon: String, priority: Bool = false) {
            guard !value.isEmpty else { return }
            let s = QuickSuggestion(label: label, value: value, icon: icon)
            priority ? results.insert(s, at: 0) : results.append(s)
        }

        // Données contextuelles prioritaires
        if ctx.contains("prenom") || ctx.contains("prénom") || ctx.contains("first") || ctx.contains("given") {
            add("Prénom", profile.firstName, "person", priority: true)
        }
        if ctx.contains("nom") || ctx.contains("last") || ctx.contains("family") || ctx.contains("surname") {
            add("Nom", profile.lastName, "person", priority: true)
        }
        if ctx.contains("email") || ctx.contains("mail") || field.type == "email" {
            add("Email", profile.email, "envelope", priority: true)
        }
        if ctx.contains("phone") || ctx.contains("tel") || ctx.contains("mobile") || field.type == "tel" {
            add("Téléphone", profile.phone, "phone", priority: true)
        }
        if ctx.contains("addr") || ctx.contains("rue") || ctx.contains("street") {
            add("Adresse", profile.address, "mappin.circle", priority: true)
        }
        if ctx.contains("city") || ctx.contains("ville") || ctx.contains("location") {
            add("Ville", profile.city, "mappin", priority: true)
        }
        if ctx.contains("zip") || ctx.contains("postal") {
            add("Code postal", profile.postalCode, "mappin", priority: true)
        }
        if ctx.contains("job") || ctx.contains("poste") || ctx.contains("title") || ctx.contains("titre") || ctx.contains("position") {
            add("Poste", profile.jobTitle, "briefcase", priority: true)
        }
        if ctx.contains("skill") || ctx.contains("compét") || ctx.contains("technolog") {
            add("Compétences", profile.skills, "star.fill", priority: true)
        }
        if ctx.contains("linkedin") {
            add("LinkedIn", profile.linkedIn, "link", priority: true)
        }
        if ctx.contains("portfolio") || ctx.contains("website") || ctx.contains("site") {
            add("Portfolio", profile.portfolio, "globe", priority: true)
        }
        if ctx.contains("salary") || ctx.contains("salaire") || ctx.contains("rémunér") || ctx.contains("pretent") {
            add("Prétentions", profile.salary, "eurosign.circle", priority: true)
        }
        if ctx.contains("avail") || ctx.contains("disponib") {
            add("Disponibilité", profile.availability, "calendar", priority: true)
        }

        // Toujours proposer les données de base si pas déjà en priorité
        if !results.contains(where: { $0.label == "Nom complet" }) && !profile.fullName.isEmpty {
            add("Nom complet", profile.fullName, "person.fill")
        }
        if !results.contains(where: { $0.label == "Prénom" }) {
            add("Prénom", profile.firstName, "person")
        }
        if !results.contains(where: { $0.label == "Nom" }) {
            add("Nom", profile.lastName, "person")
        }
        if !results.contains(where: { $0.label == "Email" }) {
            add("Email", profile.email, "envelope")
        }
        if !results.contains(where: { $0.label == "Téléphone" }) {
            add("Téléphone", profile.phone, "phone")
        }
        if !results.contains(where: { $0.label == "Ville" }) {
            add("Ville", profile.city, "mappin")
        }

        return results.filter { !$0.value.isEmpty }.prefix(10).map { $0 }
    }

    /// Construit le prompt RAG pour le LLM local : profil complet + contexte du champ.
    static func ragPrompt(for field: FieldContext, profile: UserProfile) -> String {
        var ctx = "Profil du candidat :\n"
        if !profile.fullName.isEmpty        { ctx += "- Nom complet : \(profile.fullName)\n" }
        if !profile.email.isEmpty           { ctx += "- Email : \(profile.email)\n" }
        if !profile.phone.isEmpty           { ctx += "- Téléphone : \(profile.phone)\n" }
        if !profile.city.isEmpty            { ctx += "- Ville : \(profile.city)\n" }
        if !profile.jobTitle.isEmpty        { ctx += "- Poste recherché : \(profile.jobTitle)\n" }
        if !profile.yearsExperience.isEmpty { ctx += "- Expérience : \(profile.yearsExperience) ans\n" }
        if !profile.education.isEmpty       { ctx += "- Formation : \(profile.education)\n" }
        if !profile.skills.isEmpty          { ctx += "- Compétences : \(profile.skills)\n" }
        if !profile.bio.isEmpty             { ctx += "- Bio : \(profile.bio)\n" }
        if !profile.salary.isEmpty          { ctx += "- Prétentions salariales : \(profile.salary)\n" }
        if !profile.availability.isEmpty    { ctx += "- Disponibilité : \(profile.availability)\n" }

        let fieldLabel = field.displayLabel
        return """
        \(ctx)
        Remplis le champ "\(fieldLabel)" d'un formulaire de candidature en utilisant uniquement les informations ci-dessus.
        Réponds UNIQUEMENT avec le texte à insérer dans le champ, sans introduction ni explication.
        """
    }
}

// MARK: - Overlay AutoFill

struct AutoFillOverlay: View {
    let field: FieldContext
    let onInject: (String) -> Void
    let onDismiss: () -> Void

    @EnvironmentObject var profile: UserProfile
    @StateObject private var llm = LocalLLM.shared

    @State private var showAISheet = false
    @State private var aiText = ""
    @State private var isGenerating = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header
            HStack {
                Image(systemName: "keyboard.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(field.displayLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.body)
                }
            }

            // Chips profil
            let suggestions = ProfileAutoFill.suggestions(for: field, profile: profile)
            if !suggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions) { s in
                            Button {
                                onInject(s.value)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: s.icon)
                                        .font(.caption2)
                                    Text(s.value.prefix(25))
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.blue.opacity(0.12))
                                .foregroundStyle(.blue)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Bouton IA (uniquement si modèle chargé)
            if llm.state.isReady {
                Button {
                    prepareAI()
                    showAISheet = true
                } label: {
                    HStack {
                        Image(systemName: "sparkles")
                        Text("Générer avec l'IA locale")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color(.systemGray5))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            } else if llm.state == .idle {
                Text("Chargez un modèle dans l'onglet Assistant IA pour la génération automatique")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.12), radius: 12, y: -4)
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
        .sheet(isPresented: $showAISheet) {
            AIFieldSheet(
                fieldLabel: field.displayLabel,
                text: $aiText,
                isGenerating: $isGenerating
            ) { text in
                onInject(text)
                showAISheet = false
                onDismiss()
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private func prepareAI() {
        guard aiText.isEmpty else { return }
        aiText = ""
        isGenerating = true
        let system = "Tu es un assistant de recrutement expert. Réponds UNIQUEMENT avec le texte à insérer dans le champ du formulaire, en français, de façon professionnelle. Aucune introduction, aucune explication."
        let user = ProfileAutoFill.ragPrompt(for: field, profile: profile)

        Task {
            do {
                try await llm.generate(system: system, user: user) { @MainActor text in
                    aiText = text
                }
            } catch {
                aiText = AIEngine.shared.generate(for: .bio, profile: profile)
            }
            await MainActor.run { isGenerating = false }
        }
    }
}

// MARK: - Sheet réponse IA

struct AIFieldSheet: View {
    let fieldLabel: String
    @Binding var text: String
    @Binding var isGenerating: Bool
    let onInsert: (String) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isGenerating && text.isEmpty {
                    Spacer()
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Génération en cours...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                } else {
                    ScrollView {
                        Text(text.isEmpty ? " " : text)
                            .font(.body)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                    }

                    Divider()

                    Button {
                        onInsert(text)
                    } label: {
                        Label("Insérer dans le champ", systemImage: "arrow.down.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .padding()
                    }
                    .disabled(text.isEmpty || isGenerating)
                }
            }
            .navigationTitle(fieldLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isGenerating {
                        ProgressView().scaleEffect(0.8)
                    }
                }
            }
        }
    }
}
