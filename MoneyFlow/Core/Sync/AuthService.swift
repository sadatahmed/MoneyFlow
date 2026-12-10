//
//  AuthService.swift
//  MoneyFlow
//

import Combine
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import GoogleSignIn
import UIKit

/// The signed-in person, as far as sync needs to know.
struct SyncUser: Equatable {
    let uid: String
    let email: String?
    var displayName: String? = nil

    /// How the account is named in Settings, like the Android app.
    var label: String { email ?? displayName ?? "Your account" }
}

/// A sign-in or sync failure, worded for people.
struct SyncAuthError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// Starts Firebase only when this build includes `GoogleService-Info.plist`, so the app works
/// (without sync) on builds that don't.
enum FirebaseBootstrap {
    static var isConfigured: Bool { FirebaseApp.app() != nil }

    static func configureIfPossible() {
        guard FirebaseApp.app() == nil else { return }
        #if DEBUG
        // Testing against the local Firebase Emulator Suite (never the real project):
        // launch with FIREBASE_EMULATOR_HOST=127.0.0.1 in the environment.
        if let host = ProcessInfo.processInfo.environment["FIREBASE_EMULATOR_HOST"], !host.isEmpty {
            let options = FirebaseOptions(googleAppID: "1:1234567890:ios:0000000000000000", gcmSenderID: "1234567890")
            options.projectID = "demo-moneyflow"
            options.apiKey = "demo-api-key-for-emulator-only-000000"
            FirebaseApp.configure(options: options)
            Auth.auth().useEmulator(withHost: host, port: 9099)
            let settings = Firestore.firestore().settings
            settings.host = "\(host):8080"
            settings.isSSLEnabled = false
            Firestore.firestore().settings = settings
            return
        }
        #endif
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else { return }
        FirebaseApp.configure()
    }
}

/// Sign-in for cloud sync: email and password, or Google when this build is set up for it.
@MainActor
final class AuthService: ObservableObject {
    static let shared = AuthService()

    @Published private(set) var user: SyncUser?
    private var handle: AuthStateDidChangeListenerHandle?

    var isAvailable: Bool { FirebaseBootstrap.isConfigured }

    /// Google sign-in needs the Firebase client id and its URL scheme in Info.plist.
    var supportsGoogle: Bool {
        guard isAvailable, let clientID = FirebaseApp.app()?.options.clientID else { return false }
        let reversed = clientID.components(separatedBy: ".").reversed().joined(separator: ".")
        let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        return types.contains { ($0["CFBundleURLSchemes"] as? [String] ?? []).contains(reversed) }
    }

    func start() {
        guard isAvailable, handle == nil else { return }
        user = Auth.auth().currentUser.map { SyncUser(uid: $0.uid, email: $0.email, displayName: $0.displayName) }
        handle = Auth.auth().addStateDidChangeListener { [weak self] _, firebaseUser in
            Task { @MainActor in self?.user = firebaseUser.map { SyncUser(uid: $0.uid, email: $0.email, displayName: $0.displayName) } }
        }
    }

    func signIn(email: String, password: String) async throws {
        do {
            try await Auth.auth().signIn(withEmail: email.trimmingCharacters(in: .whitespaces), password: password)
        } catch {
            throw Self.readable(error)
        }
    }

    func createAccount(email: String, password: String) async throws {
        do {
            try await Auth.auth().createUser(withEmail: email.trimmingCharacters(in: .whitespaces), password: password)
        } catch {
            throw Self.readable(error)
        }
    }

    func sendPasswordReset(email: String) async throws {
        do {
            try await Auth.auth().sendPasswordReset(withEmail: email.trimmingCharacters(in: .whitespaces))
        } catch {
            throw Self.readable(error)
        }
    }

    func signInWithGoogle() async throws {
        guard let clientID = FirebaseApp.app()?.options.clientID else { throw SyncAuthError("Google sign-in isn't set up in this build.") }
        guard let root = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first else {
            throw SyncAuthError("Couldn't show Google sign-in.")
        }
        var presenter = root
        while let presented = presenter.presentedViewController { presenter = presented }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
            guard let idToken = result.user.idToken?.tokenString else { throw SyncAuthError("Google didn't return an account.") }
            let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: result.user.accessToken.tokenString)
            try await Auth.auth().signIn(with: credential)
        } catch let error as GIDSignInError where error.code == .canceled {
            throw CancellationError()
        } catch let error as SyncAuthError {
            throw error
        } catch {
            throw Self.readable(error)
        }
    }

    func signOut() {
        try? Auth.auth().signOut()
        GIDSignIn.sharedInstance.signOut()
    }

    private static func readable(_ error: Error) -> SyncAuthError {
        let code = AuthErrorCode(rawValue: (error as NSError).code)
        switch code {
        case .wrongPassword, .invalidCredential, .userNotFound: return SyncAuthError("That email and password don't match an account.")
        case .invalidEmail: return SyncAuthError("Enter a valid email address.")
        case .emailAlreadyInUse: return SyncAuthError("There's already an account with this email. Sign in instead.")
        case .weakPassword: return SyncAuthError("Use a password with at least 6 characters.")
        case .networkError: return SyncAuthError("Couldn't reach the server. Check your internet connection.")
        case .tooManyRequests: return SyncAuthError("Too many attempts. Wait a minute and try again.")
        default: return SyncAuthError(error.localizedDescription)
        }
    }
}
