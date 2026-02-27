import SwiftUI
import AuthenticationServices
import SwiftData

struct StartView: View {
    @StateObject private var auth = AuthViewModel()
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \UserAccount.displayName) private var accounts: [UserAccount]

    @State private var selectedAccount: UserAccount?
    @State private var selectedProfile: ChildProfile?

    // Demo username/password inputs
    @State private var username = ""
    @State private var password = ""

    var body: some View {
        switch auth.state {
        case .signedOut:
            signInOptions
        case .signingIn:
            ProgressView("Signing in...")
        case .signedIn(let userID):
            accountAndProfilePicker(userID: userID)
        }
    }

    // MARK: - Sign in UI
    private var signInOptions: some View {
        VStack(spacing: 16) {
            Text("Welcome to ChitChat").font(.largeTitle).bold()
            Text("Sign in to sync your writing progress across devices.")
                .font(.subheadline).foregroundStyle(.secondary)

            SignInWithAppleButton(.signIn) { request in
                request.requestedScopes = [.fullName, .email]
            } onCompletion: { result in
                auth.handleAppleCompletion(result: result)
            }
            .signInWithAppleButtonStyle(.black)
            .frame(height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Button {
                auth.signInWithGooglePlaceholder()
            } label: {
                HStack { Image(systemName: "g.circle"); Text("Sign in with Google (Placeholder)") }
            }
            .buttonStyle(.bordered)

            VStack(spacing: 8) {
                TextField("Username", text: $username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                SecureField("Password", text: $password)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button("Sign Up") { auth.signUp(username: username, password: password) }
                    Button("Sign In") { auth.signIn(username: username, password: password) }
                }
            }
            .padding(.top, 8)
        }
        .padding()
    }

    // MARK: - Account and Profile selection
    @ViewBuilder
    private func accountAndProfilePicker(userID: String) -> some View {
        let account = ensureAccount(for: userID)
        if let profile = selectedProfile {
            ContentView(initialProfile: profile)
        } else {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Choose a profile").font(.title2).bold()
                    Spacer()
                    Button("Sign Out") { auth.signOut() }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(account.profiles) { profile in
                            ProfileCard(profile: profile, isSelected: selectedProfile?.id == profile.id)
                                .onTapGesture { selectedProfile = profile }
                        }
                        Button {
                            addProfile(to: account)
                        } label: {
                            Label("Add Profile", systemImage: "plus.circle.fill")
                                .padding()
                                .background(.thinMaterial)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }

                if let profile = selectedProfile {
                    NavigationLink(destination: ContentView(initialProfile: profile)) {
                        Label("Continue", systemImage: "arrow.right.circle.fill")
                            .font(.title3)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .onAppear { self.selectedProfile = account.profiles.first }
        }
    }

    private func ensureAccount(for userID: String) -> UserAccount {
        if let found = accounts.first(where: { $0.id == userID }) {
            selectedAccount = found
            return found
        }
        let new = UserAccount(id: userID, displayName: userID)
        modelContext.insert(new)
        try? modelContext.save()
        selectedAccount = new
        return new
    }

    private func addProfile(to account: UserAccount) {
        let profile = ChildProfile(name: "Learner \(account.profiles.count + 1)", avatarSymbol: "person.circle", account: account)
        account.profiles.append(profile)
        modelContext.insert(profile)
        try? modelContext.save()
        selectedProfile = profile
    }
}

private struct ProfileCard: View {
    let profile: ChildProfile
    let isSelected: Bool

    var body: some View {
        VStack {
            Image(systemName: profile.avatarSymbol)
                .resizable()
                .scaledToFit()
                .frame(width: 60, height: 60)
                .padding(8)
            Text(profile.name)
                .font(.headline)
        }
        .padding()
        .background(
            isSelected ? Color.blue.opacity(0.15) : Color.clear
        )
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

