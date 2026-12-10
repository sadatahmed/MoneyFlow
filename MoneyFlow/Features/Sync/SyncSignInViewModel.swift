//
//  SyncSignInViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Turning cloud sync on: sign in, then decide how this phone's data and the account's combine.
@MainActor
final class SyncSignInViewModel: ObservableObject {
    enum Step: Equatable {
        case chooseMethod
        case email
        case working(String)
        /// Both this phone and the account have data.
        case choose(localTransactions: Int, cloudTransactions: Int)
        case done(String)
    }

    @Published var step: Step = .chooseMethod
    @Published var email = ""
    @Published var password = ""
    @Published var isCreatingAccount = false
    @Published var alert: AlertContent?

    private let auth: AuthService
    private let engine: SyncEngine

    init(auth: AuthService = .shared, engine: SyncEngine = .shared) {
        self.auth = auth
        self.engine = engine
        // Signed in already (e.g. the app closed mid-way): go straight to setting up.
        if case .needsFirstSync = engine.status {
            Task { await self.continueAfterSignIn() }
        }
    }

    var supportsGoogle: Bool { auth.supportsGoogle }
    var canSubmitEmail: Bool { email.contains("@") && password.count >= 6 }

    func signInWithGoogle() {
        Task {
            step = .working("Signing in…")
            do {
                try await auth.signInWithGoogle()
                await continueAfterSignIn()
            } catch is CancellationError {
                step = .chooseMethod
            } catch {
                step = .chooseMethod
                alert = AlertContent(error: error, fallbackTitle: "Couldn't Sign In")
            }
        }
    }

    func submitEmail() {
        Task {
            step = .working(isCreatingAccount ? "Creating your account…" : "Signing in…")
            do {
                if isCreatingAccount {
                    try await auth.createAccount(email: email, password: password)
                } else {
                    try await auth.signIn(email: email, password: password)
                }
                await continueAfterSignIn()
            } catch {
                step = .email
                alert = AlertContent(error: error, fallbackTitle: isCreatingAccount ? "Couldn't Create Account" : "Couldn't Sign In")
            }
        }
    }

    func sendPasswordReset() {
        Task {
            do {
                try await auth.sendPasswordReset(email: email)
                alert = AlertContent(title: "Check Your Email", message: "We sent a link to \(email) to reset your password.")
            } catch {
                alert = AlertContent(error: error, fallbackTitle: "Couldn't Send Email")
            }
        }
    }

    func choose(_ choice: FirstSyncChoice) {
        Task { await finish(choice) }
    }

    private func continueAfterSignIn() async {
        step = .working("Checking your account…")
        do {
            switch try await engine.planFirstSync() {
            case .upload:
                await finish(.upload)
            case .download:
                await finish(.useCloud)
            case let .choose(local, cloud):
                step = .choose(localTransactions: local, cloudTransactions: cloud)
            }
        } catch {
            step = .chooseMethod
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Turn On Sync")
        }
    }

    private func finish(_ choice: FirstSyncChoice) async {
        step = .working(choice == .upload ? "Uploading your data…" : "Downloading your data…")
        do {
            try await engine.completeFirstSync(choice)
            step = .done(choice == .upload
                ? "Your data is backed up. Sign in with the same account on another phone to use it there."
                : "This phone now has your account's data and stays in step with your other phones.")
        } catch {
            step = .chooseMethod
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Turn On Sync")
        }
    }
}
