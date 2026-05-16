import Foundation

class UserProfile: ObservableObject {
    @Published var firstName: String = "" { didSet { save() } }
    @Published var lastName: String = "" { didSet { save() } }
    @Published var email: String = "" { didSet { save() } }
    @Published var phone: String = "" { didSet { save() } }
    @Published var address: String = "" { didSet { save() } }
    @Published var city: String = "" { didSet { save() } }
    @Published var postalCode: String = "" { didSet { save() } }
    @Published var jobTitle: String = "" { didSet { save() } }
    @Published var yearsExperience: String = "" { didSet { save() } }
    @Published var education: String = "" { didSet { save() } }
    @Published var skills: String = "" { didSet { save() } }
    @Published var bio: String = "" { didSet { save() } }
    @Published var linkedIn: String = "" { didSet { save() } }
    @Published var portfolio: String = "" { didSet { save() } }
    @Published var salary: String = "" { didSet { save() } }
    @Published var availability: String = "" { didSet { save() } }

    private let storageKey = "candidateProfile_v1"

    init() { load() }

    var fullName: String {
        [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")
    }

    var isComplete: Bool {
        !firstName.isEmpty && !lastName.isEmpty && !email.isEmpty && !jobTitle.isEmpty
    }

    var completionPercentage: Double {
        let fields = [firstName, lastName, email, phone, address, city, jobTitle, yearsExperience, education, skills, bio]
        return Double(fields.filter { !$0.isEmpty }.count) / Double(fields.count)
    }

    private func save() {
        let data: [String: String] = [
            "firstName": firstName, "lastName": lastName,
            "email": email, "phone": phone,
            "address": address, "city": city, "postalCode": postalCode,
            "jobTitle": jobTitle, "yearsExperience": yearsExperience,
            "education": education, "skills": skills, "bio": bio,
            "linkedIn": linkedIn, "portfolio": portfolio,
            "salary": salary, "availability": availability
        ]
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func load() {
        guard let data = UserDefaults.standard.dictionary(forKey: storageKey) as? [String: String] else { return }
        firstName = data["firstName"] ?? ""
        lastName = data["lastName"] ?? ""
        email = data["email"] ?? ""
        phone = data["phone"] ?? ""
        address = data["address"] ?? ""
        city = data["city"] ?? ""
        postalCode = data["postalCode"] ?? ""
        jobTitle = data["jobTitle"] ?? ""
        yearsExperience = data["yearsExperience"] ?? ""
        education = data["education"] ?? ""
        skills = data["skills"] ?? ""
        bio = data["bio"] ?? ""
        linkedIn = data["linkedIn"] ?? ""
        portfolio = data["portfolio"] ?? ""
        salary = data["salary"] ?? ""
        availability = data["availability"] ?? ""
    }
}
