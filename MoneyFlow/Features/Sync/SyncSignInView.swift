//
//  SyncSignInView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet that signs in and turns cloud sync on. Closes itself when sync is on.
/// Works with the same account as the Android app.
struct SyncSignInView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = SyncSignInViewModel()

    private var isEmailStep: Bool { viewModel.step == .email }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    switch viewModel.step {
                    case .chooseMethod: chooseMethod
                    case .email: emailForm
                    case let .working(message): working(message)
                    case let .choose(local, cloud): chooseData(local: local, cloud: cloud)
                    case .done: EmptyView()
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle("Cloud Sync")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isEmailStep ? "Back" : "Not Now") {
                        if isEmailStep { viewModel.back() } else { dismiss() }
                    }
                }
            }
            .alert($viewModel.alert)
            .onChange(of: viewModel.step) { _, step in
                if step == .done { dismiss() }
            }
        }
    }

    private func header(_ icon: String, _ title: String, _ message: String) -> some View {
        VStack(spacing: 10) {
            IconBadge(systemName: icon, size: 72, filled: true, largeGlyph: true)
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(AppPalette.ink)
                .multilineTextAlignment(.center)
            Text(message)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
    }

    /// Centred bold link, e.g. "Forgot password?".
    private func textLink(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppPalette.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var chooseMethod: some View {
        Group {
            header("arrow.triangle.2.circlepath.icloud.fill", "Sign in to sync",
                   "Your money is saved to your own account, so you can see it on any phone. Only you can read it.")
            if viewModel.supportsGoogle {
                Button {
                    viewModel.signInWithGoogle()
                } label: {
                    Label("Continue with Google", systemImage: "person.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            Button {
                viewModel.showEmailForm()
            } label: {
                Label("Continue with email", systemImage: "envelope.fill")
            }
            .buttonStyle(SecondaryButtonStyle())
            caption("Not Now keeps everything on this phone only.")
        }
    }

    private var emailForm: some View {
        Group {
            header("envelope.fill",
                   viewModel.isCreatingAccount ? "Create an account" : "Sign in with email",
                   viewModel.isCreatingAccount ? "Use a password with at least 6 characters." : "Use the email and password you synced with before.")
            VStack(spacing: 0) {
                TextField("Email", text: $viewModel.email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(16)
                Divider().padding(.leading, 16)
                SecureField("Password", text: $viewModel.password)
                    .textContentType(viewModel.isCreatingAccount ? .newPassword : .password)
                    .padding(16)
            }
            .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            Button(viewModel.isCreatingAccount ? "Create Account" : "Sign In", action: viewModel.submitEmail)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!viewModel.canSubmitEmail)
            textLink(viewModel.isCreatingAccount ? "I already have an account" : "Create a new account") {
                viewModel.isCreatingAccount.toggle()
            }
            if !viewModel.isCreatingAccount {
                textLink("Forgot password?", action: viewModel.resetPassword)
            }
        }
    }

    private func working(_ message: String) -> some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
                .tint(AppPalette.ink)
            Text(message)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 96)
    }

    private func chooseData(local: Int, cloud: Int) -> some View {
        Group {
            header("icloud.fill", "Your account already has data",
                   "The account has \(cloud) \(cloud == 1 ? "transaction" : "transactions"), and this phone has \(local).")
            Button("Combine Both") { viewModel.choose(.combine) }
                .buttonStyle(PrimaryButtonStyle())
            caption("Keeps everything from both. Accounts and categories with the same name are merged, and transactions already in the account aren't added twice.")
            Color.clear.frame(height: 4)
            Button("Use the Account's Data") { viewModel.choose(.useCloud) }
                .buttonStyle(SecondaryButtonStyle())
            caption("Replaces what's on this phone with the account's data.")
        }
    }
}
