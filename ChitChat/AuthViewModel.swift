import SwiftUI
import Combine
import AuthenticationServices
import CryptoKit

@MainActor
final class AuthViewModel: ObservableObject {
    
    enum AuthState {
        case signedOut
        case signingIn
        case signedIn(userID: String)
    }

    @Published var state: AuthState = .signedOut

    // Username/password demo storage (in-memory for demo; replace with Keychain in production)
    private var demoUsers: [String: String] = [:] // username: password

    // MARK: - Sign in with Apple
    private var currentNonce: String?

    func startSignInWithApple() {
        state = .signingIn
    }

    func handleAppleCompletion(result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let auth):
            if let credential = auth.credential as? ASAuthorizationAppleIDCredential {
                // Use user identifier as stable ID for scoping profiles and data
                let userID = credential.user
                self.state = .signedIn(userID: userID)
            } else {
                self.state = .signedOut
            }
        case .failure:
            self.state = .signedOut
        }
    }

    // MARK: - Username / Password (demo)
    func signUp(username: String, password: String) {
        guard !username.isEmpty, !password.isEmpty else { return }
        demoUsers[username] = password
        state = .signedIn(userID: "local_\(username)")
    }

    func signIn(username: String, password: String) {
        guard !username.isEmpty, !password.isEmpty else { return }
        if demoUsers[username] == password {
            state = .signedIn(userID: "local_\(username)")
        } else {
            // For demo, allow sign-in even if not previously signed up
            demoUsers[username] = password
            state = .signedIn(userID: "local_\(username)")
        }
    }

    // MARK: - Google Placeholder
    func signInWithGooglePlaceholder() {
        // Hook up GoogleSignIn SDK here. For now, simulate success.
        state = .signedIn(userID: "google_demo_user")
    }

    func signOut() {
        state = .signedOut
    }
}

