import Foundation

enum SuggestionCategory: String, CaseIterable, Identifiable {
    case bio = "Présentation"
    case skills = "Compétences"
    case coverLetter = "Lettre de motivation"
    case emailApply = "Email candidature"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .bio: return "person.text.rectangle"
        case .skills: return "list.bullet.clipboard"
        case .coverLetter: return "doc.text"
        case .emailApply: return "envelope"
        }
    }
}

final class AIEngine {
    static let shared = AIEngine()

    // URL du serveur Ollama. Sur simulateur = localhost.
    // Sur device réel : remplacer par l'IP du Mac sur le même réseau Wi-Fi.
    // ex: "http://192.168.1.10:11434"
    var ollamaBaseURL = "http://localhost:11434"

    // MARK: - Ollama streaming

    private struct OllamaRequest: Encodable {
        let model: String
        let prompt: String
        let stream: Bool = true
    }

    private struct OllamaChunk: Decodable {
        let response: String
        let done: Bool
    }

    /// Retourne un AsyncThrowingStream de tokens générés par Ollama.
    /// Lance une erreur si Ollama n'est pas disponible ou le modèle absent.
    func ollamaStream(
        for category: SuggestionCategory,
        profile: UserProfile,
        model: String
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    let prompt = self.buildPrompt(for: category, profile: profile)
                    guard let url = URL(string: "\(self.ollamaBaseURL)/api/generate") else {
                        throw URLError(.badURL)
                    }
                    var request = URLRequest(url: url)
                    request.httpMethod = "POST"
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.httpBody = try JSONEncoder().encode(
                        OllamaRequest(model: model, prompt: prompt)
                    )
                    request.timeoutInterval = 120

                    let (bytes, _) = try await URLSession.shared.bytes(for: request)
                    for try await line in bytes.lines {
                        guard !line.isEmpty else { continue }
                        if let data = line.data(using: .utf8),
                           let chunk = try? JSONDecoder().decode(OllamaChunk.self, from: data) {
                            continuation.yield(chunk.response)
                            if chunk.done { break }
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    /// Vérifie qu'Ollama est lancé et renvoie la liste des modèles disponibles.
    func fetchAvailableModels() async -> [String] {
        guard let url = URL(string: "\(ollamaBaseURL)/api/tags") else { return [] }
        var request = URLRequest(url: url)
        request.timeoutInterval = 3
        guard let (data, _) = try? await URLSession.shared.data(for: request) else { return [] }

        struct TagsResponse: Decodable {
            struct Model: Decodable { let name: String }
            let models: [Model]
        }
        guard let parsed = try? JSONDecoder().decode(TagsResponse.self, from: data) else { return [] }
        return parsed.models.map(\.name)
    }

    // MARK: - Prompts

    private func buildPrompt(for category: SuggestionCategory, profile: UserProfile) -> String {
        var ctx = "Profil du candidat :\n"
        if !profile.fullName.isEmpty        { ctx += "- Nom : \(profile.fullName)\n" }
        if !profile.jobTitle.isEmpty        { ctx += "- Poste recherché : \(profile.jobTitle)\n" }
        if !profile.yearsExperience.isEmpty { ctx += "- Expérience : \(profile.yearsExperience) ans\n" }
        if !profile.education.isEmpty       { ctx += "- Formation : \(profile.education)\n" }
        if !profile.skills.isEmpty          { ctx += "- Compétences : \(profile.skills)\n" }
        if !profile.city.isEmpty            { ctx += "- Ville : \(profile.city)\n" }
        if !profile.bio.isEmpty             { ctx += "- Bio actuelle : \(profile.bio)\n" }

        switch category {
        case .bio:
            return ctx + "\nRédige une présentation professionnelle concise (3 à 4 phrases) en français pour ce candidat. Réponds uniquement avec la présentation, sans introduction."
        case .skills:
            return ctx + "\nListe 8 à 10 compétences clés pertinentes pour ce profil, en français. Format : une compétence par ligne précédée de •. Réponds uniquement avec la liste."
        case .coverLetter:
            return ctx + "\nRédige une lettre de motivation professionnelle complète en français : date, formule d'appel, 3 paragraphes, formule de politesse et signature. Réponds uniquement avec la lettre."
        case .emailApply:
            return ctx + "\nRédige un email de candidature court et professionnel en français avec objet, corps et signature. Réponds uniquement avec l'email."
        }
    }

    // MARK: - Templates locaux (fallback si Ollama absent)

    func generate(for category: SuggestionCategory, profile: UserProfile) -> String {
        switch category {
        case .bio:          return generateBio(profile)
        case .skills:       return generateSkills(profile)
        case .coverLetter:  return generateCoverLetter(profile)
        case .emailApply:   return generateEmail(profile)
        }
    }

    private let skillMap: [String: [String]] = [
        "développeur ios":     ["Swift", "SwiftUI", "UIKit", "Xcode", "Core Data", "Combine", "TestFlight", "REST API", "Git"],
        "développeur android": ["Kotlin", "Java", "Android Studio", "Jetpack Compose", "Firebase", "REST API", "Git"],
        "développeur web":     ["JavaScript", "TypeScript", "React", "Node.js", "HTML/CSS", "REST API", "Git", "SQL"],
        "développeur":         ["Swift", "Python", "Git", "REST API", "Agile/Scrum", "Tests unitaires", "CI/CD"],
        "chef de projet":      ["Gestion de projet", "Agile/Scrum", "Jira", "Communication", "Leadership", "Planification"],
        "designer":            ["Figma", "Adobe XD", "Photoshop", "Illustrator", "Design system", "UX research"],
        "data":                ["Python", "SQL", "Pandas", "Scikit-learn", "Tableau", "Power BI", "Machine Learning"],
        "marketing":           ["SEO/SEA", "Google Analytics", "Social Media", "Content Marketing", "Email Marketing", "CRM"],
        "commercial":          ["Prospection", "Négociation", "CRM", "Relation client", "Closing", "Reporting"],
        "comptable":           ["Comptabilité générale", "Fiscalité", "Bilan", "Excel", "Sage", "Cegid"],
        "rh":                  ["Recrutement", "GPEC", "Paie", "Droit du travail", "Formation", "HRIS"],
    ]

    private func generateBio(_ p: UserProfile) -> String {
        let name = p.fullName.isEmpty ? "Candidat·e" : p.fullName
        let title = p.jobTitle.isEmpty ? "professionnel·le" : p.jobTitle
        let exp = p.yearsExperience.isEmpty ? "" : " avec \(p.yearsExperience) ans d'expérience"
        let loc = p.city.isEmpty ? "" : ", basé·e à \(p.city)"
        return "\(name) est \(title)\(exp)\(loc). Passionné·e par mon domaine, je recherche de nouveaux défis professionnels.\(p.skills.isEmpty ? "" : "\n\nCompétences : \(p.skills).")"
    }

    private func generateSkills(_ p: UserProfile) -> String {
        let title = p.jobTitle.lowercased()
        var suggested: [String] = []
        for (key, values) in skillMap where title.contains(key) {
            suggested = values; break
        }
        if suggested.isEmpty {
            suggested = ["Communication", "Travail en équipe", "Adaptabilité", "Gestion du temps", "Organisation", "Autonomie"]
        }
        let existing = p.skills.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        return (existing + suggested).uniqued().prefix(10).map { "• \($0)" }.joined(separator: "\n")
    }

    private func generateCoverLetter(_ p: UserProfile) -> String {
        let name = p.fullName.isEmpty ? "[Votre nom]" : p.fullName
        let title = p.jobTitle.isEmpty ? "ce poste" : "un poste de \(p.jobTitle)"
        let exp = p.yearsExperience.isEmpty ? "plusieurs années" : "\(p.yearsExperience) ans"
        return """
        \(p.city.isEmpty ? "Paris" : p.city), le \(formattedDate())

        Madame, Monsieur,

        Votre offre pour \(title) a retenu mon attention. Fort·e de \(exp) d'expérience, je suis convaincu·e que mon profil correspond à vos attentes.

        \(p.bio.isEmpty ? "Au cours de ma carrière, j'ai développé de solides compétences." : p.bio)

        Je serais ravi·e de vous présenter ma candidature lors d'un entretien.

        Cordialement,
        \(name)\(p.phone.isEmpty ? "" : "\nTél : \(p.phone)")\(p.email.isEmpty ? "" : "\nEmail : \(p.email)")
        """
    }

    private func generateEmail(_ p: UserProfile) -> String {
        let name = p.fullName.isEmpty ? "[Votre nom]" : p.fullName
        return """
        Objet : Candidature\(p.jobTitle.isEmpty ? "" : " – \(p.jobTitle)") – \(name)

        Madame, Monsieur,

        Je me permets de vous contacter afin de soumettre ma candidature\(p.jobTitle.isEmpty ? "" : " pour un poste de \(p.jobTitle)").

        \(p.bio.isEmpty ? "Mon parcours m'a permis d'acquérir de solides compétences dans mon domaine." : p.bio)

        Je reste disponible pour tout échange et vous transmets ci-joint mon CV.

        Cordialement,
        \(name)\(p.phone.isEmpty ? "" : "\nTél : \(p.phone)")\(p.email.isEmpty ? "" : "\nEmail : \(p.email)")
        """
    }

    private func formattedDate() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.dateStyle = .long
        return f.string(from: Date())
    }
}

private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
