//
//  SyncSignInViewModel.swift
//  MoneyFlow
//

import Combine
import Foundation

/// Turning sync on: sign in, then match this phone's data with the account's.
/// Each step is a `Step`; the view just draws the current one.
@MainActor
final class SyncSignInViewModel: ObservableObject {
    enum Step: Equatable {
        case chooseMethod
        case email
        case working(String)
        /// Both this phone and the account have data.
        case choose(localTransactions: Int, cloudTransactions: Int)
        /// Sync is on; the sheet closes itself.
        case done
    }

    @Published private(set) var step: Step = .chooseMethod
    @Published var email = ""
    @Published var password = ""
    /// Email form mode: create a new account rather than sign in.
    @Published var isCreatingAccount = false
    @Published var alert: AlertContent?

    private let auth: AuthService
    private let engine: SyncEngine

    init(auth: AuthService = .shared, engine: SyncEngine = .shared) {
        self.auth = auth
        self.engine = engine
        // Signed in already (e.g. the app closed half-way): go straight to matching the data.
        if case .needsFirstSync = engine.status {
            Task { await self.prepareFirstSync() }
        }
    }

    var supportsGoogle: Bool { auth.supportsGoogle }
    var canSubmitEmail: Bool { email.contains("@") && password.count >= 6 }

    func showEmailForm() {
        step = .email
    }

    func back() {
        step = .chooseMethod
    }

    func signInWithGoogle() {
        signIn { try await self.auth.signInWithGoogle() }
    }

    func submitEmail() {
        guard canSubmitEmail else { return }
        let creating = isCreatingAccount
        signIn {
            if creating {
                try await self.auth.createAccount(email: self.email, password: self.password)
            } else {
                try await self.auth.signIn(email: self.email, password: self.password)
            }
        }
    }

    func resetPassword() {
        guard email.contains("@") else {
            alert = AlertContent(title: "Enter Your Email", message: "Type the email you signed up with, then tap Forgot password again.")
            return
        }
        Task {
            do {
                try await auth.sendPasswordReset(email: email)
                let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
                alert = AlertContent(title: "Check Your Email", message: "We sent a link to reset your password to \(address).")
            } catch {
                alert = AlertContent(error: error, fallbackTitle: "Couldn't Send Email")
            }
        }
    }

    func choose(_ choice: FirstSyncChoice) {
        Task { await finish(choice, message: choice == .combine ? "Combining your data…" : "Downloading your data…") }
    }

    private func signIn(_ work: @escaping () async throws -> Void) {
        let previous = step
        step = .working("Signing in…")
        Task {
            do {
                try await work()
                await prepareFirstSync()
            } catch is CancellationError {
                // The person closed the Google account picker.
                step = previous
            } catch {
                step = previous
                alert = AlertContent(error: error, fallbackTitle: "Couldn't Sign In")
            }
        }
    }

    private func prepareFirstSync() async {
        step = .working("Checking your account…")
        do {
            switch try await engine.planFirstSync() {
            case .upload:
                await finish(.upload, message: "Uploading this phone's data…")
            case .download:
                await finish(.useCloud, message: "Downloading your data…")
            case let .choose(local, cloud):
                step = .choose(localTransactions: local, cloudTransactions: cloud)
            }
        } catch {
            // Signed in but couldn't reach the account: sign out so nothing is half set up.
            engine.signOut()
            step = .chooseMethod
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Turn On Sync")
        }
    }

    private func finish(_ choice: FirstSyncChoice, message: String) async {
        step = .working(message)
        do {
            try await engine.completeFirstSync(choice)
            step = .done
        } catch {
            engine.signOut()
            step = .chooseMethod
            alert = AlertContent(error: error, fallbackTitle: "Couldn't Turn On Sync")
        }
    }
}
