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

    private let skillMap: [String: [String]] = [
        "développeur ios": ["Swift", "SwiftUI", "UIKit", "Xcode", "Core Data", "Combine", "TestFlight", "REST API", "Git"],
        "développeur android": ["Kotlin", "Java", "Android Studio", "Jetpack Compose", "Firebase", "REST API", "Git"],
        "développeur web": ["JavaScript", "TypeScript", "React", "Node.js", "HTML/CSS", "REST API", "Git", "SQL"],
        "développeur": ["Swift", "Python", "Git", "REST API", "Agile/Scrum", "Tests unitaires", "CI/CD"],
        "chef de projet": ["Gestion de projet", "Agile/Scrum", "Jira", "Communication", "Leadership", "Planification"],
        "designer": ["Figma", "Adobe XD", "Photoshop", "Illustrator", "Design system", "UX research", "Prototypage"],
        "data": ["Python", "SQL", "Pandas", "Scikit-learn", "Tableau", "Power BI", "Machine Learning"],
        "marketing": ["SEO/SEA", "Google Analytics", "Social Media", "Content Marketing", "Email Marketing", "CRM"],
        "commercial": ["Prospection", "Négociation", "CRM", "Relation client", "Closing", "Reporting"],
        "comptable": ["Comptabilité générale", "Fiscalité", "Bilan", "Excel", "Sage", "Cegid"],
        "rh": ["Recrutement", "GPEC", "Paie", "Droit du travail", "Formation", "HRIS"],
        "infirmier": ["Soins infirmiers", "Urgences", "Gestion de la douleur", "Dossier patient", "Coordination d'équipe"],
    ]

    func generate(for category: SuggestionCategory, profile: UserProfile) -> String {
        switch category {
        case .bio: return generateBio(profile)
        case .skills: return generateSkills(profile)
        case .coverLetter: return generateCoverLetter(profile)
        case .emailApply: return generateEmail(profile)
        }
    }

    private func generateBio(_ p: UserProfile) -> String {
        let name = p.fullName.isEmpty ? "Candidat·e" : p.fullName
        let title = p.jobTitle.isEmpty ? "professionnel·le" : p.jobTitle
        let exp = p.yearsExperience.isEmpty ? "" : " avec \(p.yearsExperience) ans d'expérience"
        let loc = p.city.isEmpty ? "" : ", basé·e à \(p.city)"
        let edu = p.education.isEmpty ? "" : " Diplômé·e de \(p.education)."
        let skillsLine = p.skills.isEmpty ? "" : "\n\nCompétences clés : \(p.skills)."
        let salaryLine = p.salary.isEmpty ? "" : "\nPrétentions salariales : \(p.salary)."
        let availLine = p.availability.isEmpty ? "" : "\nDisponibilité : \(p.availability)."

        return """
        \(name) est \(title)\(exp)\(loc).\(edu)

        Passionné·e par mon domaine, je recherche de nouveaux défis professionnels où je pourrai mettre à profit mes compétences et continuer à évoluer.\(skillsLine)\(salaryLine)\(availLine)
        """
    }

    private func generateSkills(_ p: UserProfile) -> String {
        let title = p.jobTitle.lowercased()
        var suggested: [String] = []

        for (key, values) in skillMap {
            if title.contains(key) {
                suggested = values
                break
            }
        }

        if suggested.isEmpty {
            suggested = ["Communication", "Travail en équipe", "Adaptabilité", "Gestion du temps",
                         "Résolution de problèmes", "Organisation", "Autonomie", "Curiosité"]
        }

        let existing = p.skills.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let merged = (existing + suggested).uniqued()
        return merged.prefix(10).map { "• \($0)" }.joined(separator: "\n")
    }

    private func generateCoverLetter(_ p: UserProfile) -> String {
        let name = p.fullName.isEmpty ? "[Votre nom]" : p.fullName
        let title = p.jobTitle.isEmpty ? "ce poste" : "un poste de \(p.jobTitle)"
        let exp = p.yearsExperience.isEmpty ? "plusieurs années" : "\(p.yearsExperience) ans"
        let bioLine = p.bio.isEmpty
            ? "Au cours de ma carrière, j'ai développé de solides compétences qui me permettront de contribuer efficacement à vos projets."
            : p.bio
        let skillsLine = p.skills.isEmpty ? "" : "\nMes principales compétences incluent : \(p.skills).\n"

        return """
        \(city(p)), le \(formattedDate())

        Madame, Monsieur,

        Votre offre d'emploi pour \(title) a retenu toute mon attention. Fort·e de \(exp) d'expérience dans ce domaine, je suis convaincu·e que mon profil correspond parfaitement à vos attentes.

        \(bioLine)
        \(skillsLine)
        Dans le cadre de mes expériences passées, j'ai su démontrer ma capacité à m'adapter rapidement et à mener des projets à leur terme dans les délais impartis.

        Je serais ravi·e de vous présenter ma candidature lors d'un entretien à votre convenance.

        Dans cette attente, je vous prie d'agréer, Madame, Monsieur, l'expression de mes salutations distinguées.

        \(name)\(contactLine(p))
        """
    }

    private func generateEmail(_ p: UserProfile) -> String {
        let name = p.fullName.isEmpty ? "[Votre nom]" : p.fullName
        let subject = p.jobTitle.isEmpty ? "Candidature spontanée" : "Candidature – \(p.jobTitle) – \(name)"
        let bioLine = p.bio.isEmpty
            ? "Mon parcours professionnel m'a permis d'acquérir de solides compétences dans mon domaine."
            : p.bio

        return """
        Objet : \(subject)

        Madame, Monsieur,

        Je me permets de vous contacter afin de soumettre ma candidature\(p.jobTitle.isEmpty ? "" : " pour un poste de \(p.jobTitle)").

        \(bioLine)

        Je reste disponible pour tout échange et vous transmets ci-joint mon CV.

        Cordialement,
        \(name)\(contactLine(p))
        """
    }

    private func city(_ p: UserProfile) -> String { p.city.isEmpty ? "Paris" : p.city }

    private func contactLine(_ p: UserProfile) -> String {
        var lines: [String] = []
        if !p.phone.isEmpty { lines.append("Tél : \(p.phone)") }
        if !p.email.isEmpty { lines.append("Email : \(p.email)") }
        return lines.isEmpty ? "" : "\n" + lines.joined(separator: "\n")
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
