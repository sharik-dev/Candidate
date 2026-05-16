import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var profile: UserProfile

    var body: some View {
        NavigationStack {
            Form {
                completionHeader
                personalSection
                professionalSection
                richSection
                preferencesSection
            }
            .navigationTitle("Mon Profil")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Terminé") {
                        UIApplication.shared.sendAction(
                            #selector(UIResponder.resignFirstResponder),
                            to: nil, from: nil, for: nil
                        )
                    }
                }
            }
        }
    }

    private var completionHeader: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Complétude du profil")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(profile.completionPercentage * 100))%")
                        .font(.subheadline.bold())
                        .foregroundStyle(profile.completionPercentage > 0.8 ? .green : .orange)
                }
                ProgressView(value: profile.completionPercentage)
                    .tint(profile.completionPercentage > 0.8 ? .green : .orange)

                if !profile.fullName.isEmpty {
                    Text(profile.fullName)
                        .font(.headline)
                } else {
                    Text("Remplissez votre profil pour activer l'IA")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var personalSection: some View {
        Section("Informations personnelles") {
            TextField("Prénom", text: $profile.firstName)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)

            TextField("Nom", text: $profile.lastName)
                .textContentType(.familyName)
                .textInputAutocapitalization(.words)

            TextField("Email", text: $profile.email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            TextField("Téléphone", text: $profile.phone)
                .textContentType(.telephoneNumber)
                .keyboardType(.phonePad)

            TextField("Adresse", text: $profile.address)
                .textContentType(.streetAddressLine1)

            TextField("Ville", text: $profile.city)
                .textContentType(.addressCity)

            TextField("Code postal", text: $profile.postalCode)
                .textContentType(.postalCode)
                .keyboardType(.numberPad)
        }
    }

    private var professionalSection: some View {
        Section("Informations professionnelles") {
            TextField("Titre / Poste recherché", text: $profile.jobTitle)
                .textContentType(.jobTitle)

            TextField("Années d'expérience", text: $profile.yearsExperience)
                .keyboardType(.numberPad)

            TextField("Formation (école, diplôme)", text: $profile.education)
                .textContentType(.organizationName)

            TextField("URL LinkedIn", text: $profile.linkedIn)
                .textContentType(.URL)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            TextField("Portfolio / Site web", text: $profile.portfolio)
                .textContentType(.URL)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
        }
    }

    private var richSection: some View {
        Section("Compétences et présentation") {
            VStack(alignment: .leading, spacing: 4) {
                Text("Compétences (séparées par des virgules)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextEditor(text: $profile.skills)
                    .frame(minHeight: 70)
                    .scrollContentBackground(.hidden)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Présentation / Bio")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextEditor(text: $profile.bio)
                    .frame(minHeight: 100)
                    .scrollContentBackground(.hidden)
            }
        }
    }

    private var preferencesSection: some View {
        Section("Préférences") {
            TextField("Prétentions salariales", text: $profile.salary)

            TextField("Disponibilité (ex: immédiate, 1 mois)", text: $profile.availability)
        }
    }
}

#Preview {
    ProfileView()
        .environmentObject(UserProfile())
}
