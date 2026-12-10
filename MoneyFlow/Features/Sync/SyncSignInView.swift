//
//  SyncSignInView.swift
//  MoneyFlow
//

import SwiftUI

/// Sheet for turning cloud sync on. Works with the same account as the Android app.
struct SyncSignInView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = SyncSignInViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    switch viewModel.step {
                    case .chooseMethod: chooseMethod
                    case .email: emailForm
                    case let .working(message): working(message)
                    case let .choose(local, cloud): chooseData(local: local, cloud: cloud)
                    case let .done(message): done(message)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.systemGroupedBackground.ignoresSafeArea())
            .navigationTitle("Cloud Sync")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if case .done = viewModel.step {
                        Button("Done") { dismiss() }.fontWeight(.semibold)
                    } else {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
            .alert($viewModel.alert)
        }
    }

    private func header(_ icon: String, _ title: String, _ message: String) -> some View {
        VStack(spacing: 12) {
            IconBadge(systemName: icon, size: 64, filled: true, largeGlyph: true)
            Text(title)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    private var chooseMethod: some View {
        VStack(spacing: 24) {
            header("icloud", "Use your data on every phone",
                   "Sign in to back up your accounts, transactions, budgets and goals, and keep them in step on your iPhone and Android phones.")
            VStack(spacing: 10) {
                if viewModel.supportsGoogle {
                    Button {
                        viewModel.signInWithGoogle()
                    } label: {
                        Label("Continue with Google", systemImage: "g.circle.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                Button {
                    viewModel.step = .email
                } label: {
                    Label("Continue with Email", systemImage: "envelope.fill")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            Text("Your data stays on this phone too, so the app works offline.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var emailForm: some View {
        VStack(spacing: 24) {
            header("envelope", viewModel.isCreatingAccount ? "Create an account" : "Sign in with email",
                   "Use the same email and password on your other phones.")
            FormCard {
                FormRow(icon: "envelope", title: "Email") {
                    TextField("Email", text: $viewModel.email, prompt: Text(verbatim: "name@example.com"))
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)
                }
                FormDivider()
                FormRow(icon: "lock", title: "Password") {
                    SecureField("Password", text: $viewModel.password, prompt: Text("At least 6 characters"))
                        .textContentType(viewModel.isCreatingAccount ? .newPassword : .password)
                        .multilineTextAlignment(.trailing)
                }
            }
            Button(viewModel.isCreatingAccount ? "Create Account" : "Sign In", action: viewModel.submitEmail)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!viewModel.canSubmitEmail)
            HStack {
                Button(viewModel.isCreatingAccount ? "I have an account" : "Create an account") {
                    viewModel.isCreatingAccount.toggle()
                }
                Spacer()
                if !viewModel.isCreatingAccount {
                    Button("Forgot password?", action: viewModel.sendPasswordReset)
                        .disabled(!viewModel.email.contains("@"))
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppPalette.ink)
        }
    }

    private func working(_ message: String) -> some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
            Text(message)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 320)
    }

    private func chooseData(local: Int, cloud: Int) -> some View {
        VStack(spacing: 24) {
            header("arrow.triangle.merge", "Your account already has data",
                   "This phone has \(local) \(local == 1 ? "transaction" : "transactions") and your account has \(cloud). How should they come together?")
            VStack(spacing: 10) {
                Button {
                    viewModel.choose(.combine)
                } label: {
                    Label("Combine Both", systemImage: "arrow.triangle.merge")
                }
                .buttonStyle(PrimaryButtonStyle())
                Button {
                    viewModel.choose(.useCloud)
                } label: {
                    Label("Use the Account's Data", systemImage: "icloud.and.arrow.down")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            Text("Combine keeps everything from both, without adding the same transaction twice. Using the account's data replaces what's on this phone.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private func done(_ message: String) -> some View {
        VStack(spacing: 24) {
            header("checkmark.icloud", "Sync is on", message)
            Button("Done") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
        }
    }
}
