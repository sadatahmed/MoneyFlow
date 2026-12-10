//
//  SettingsView.swift
//  MoneyFlow
//

import SwiftUI
import UniformTypeIdentifiers

/// The Settings tab: profile, preferences, data management and about.
struct SettingsView: View {
    @StateObject private var viewModel = SettingsViewModel()
    @State private var showingImporter = false
    @State private var importFile: ImportFile?
    @ObservedObject private var sync = SyncEngine.shared
    @State private var showingSyncSignIn = false
    @State private var showingSignOutConfirmation = false
    @State private var showingSyncedErase = false

    private var syncIsOn: Bool {
        if case .on = sync.status { return true }
        return false
    }

    /// A picked CSV file waiting to be previewed.
    private struct ImportFile: Identifiable {
        let url: URL
        var id: URL { url }
    }

    /// Files people export from spreadsheets and banks.
    private static let importTypes: [UTType] = [.commaSeparatedText, .tabSeparatedText, .plainText, .text]

    @AppStorage(AppStorageKeys.userName) private var userName = ""
    @AppStorage(AppStorageKeys.currencyCode) private var currencyCode = ""
    @AppStorage(AppStorageKeys.appearance) private var appearance = AppearanceMode.system.rawValue
    @AppStorage(AppStorageKeys.budgetAlertsEnabled) private var budgetAlertsEnabled = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    profileHeader
                }

                cloudSyncSection

                Section {
                    Picker(selection: $currencyCode) {
                        Text("Device default (\(CurrencySettings.deviceCode))").tag("")
                        ForEach(CurrencyOption.all, id: \.self) { code in
                            Text(CurrencyOption.title(for: code)).tag(code)
                        }
                    } label: {
                        SettingsLabel("Currency", icon: "coloncurrencysign.circle.fill")
                    }

                    Picker(selection: $appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    } label: {
                        SettingsLabel("Appearance", icon: "circle.lefthalf.filled")
                    }

                    Toggle(isOn: Binding(
                        get: { budgetAlertsEnabled },
                        set: { newValue in
                            budgetAlertsEnabled = newValue
                            Task { budgetAlertsEnabled = await viewModel.budgetAlertsChanged(to: newValue) }
                        }
                    )) {
                        SettingsLabel("Budget alerts", icon: "bell.badge.fill")
                    }
                } header: {
                    Text("Preferences")
                } footer: {
                    Text("Budget alerts notify you when spending reaches 80% of a budget and when it goes over.")
                }

                Section("Organise") {
                    NavigationLink {
                        CategoriesView()
                    } label: {
                        SettingsLabel("Categories", icon: "tag.fill")
                    }
                    NavigationLink {
                        RecurringTransactionsView()
                    } label: {
                        LabeledContent {
                            Text("\(viewModel.repeatingCount)")
                        } label: {
                            SettingsLabel("Repeating", icon: "repeat")
                        }
                    }
                }

                Section {
                    Button {
                        viewModel.exportTransactions()
                    } label: {
                        LabeledContent {
                            Text("\(viewModel.transactionCount)")
                        } label: {
                            SettingsLabel("Export as CSV", icon: "square.and.arrow.up.fill")
                        }
                    }
                    .disabled(viewModel.transactionCount == 0)

                    Button {
                        showingImporter = true
                    } label: {
                        SettingsLabel("Import from CSV", icon: "square.and.arrow.down.fill")
                    }

                    Button(role: .destructive) {
                        if syncIsOn { showingSyncedErase = true } else { viewModel.showingResetConfirmation = true }
                    } label: {
                        Label("Erase All Data", systemImage: "trash")
                            .foregroundStyle(AppPalette.warning)
                    }
                } header: {
                    Text("Data")
                } footer: {
                    Text(syncIsOn
                         ? "Your data is on this phone and in your account. Export opens in Numbers, Excel or Google Sheets. Import reads a CSV from your bank, a spreadsheet or a MoneyFlow export."
                         : "Everything is stored only on this device. Export opens in Numbers, Excel or Google Sheets. Import reads a CSV from your bank, a spreadsheet or a MoneyFlow export.")
                }

                Section("About") {
                    LabeledContent("Version", value: viewModel.appVersion)
                }
            }
            .navigationTitle("Settings")
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: Self.importTypes) { result in
                if case let .success(url) = result { importFile = ImportFile(url: url) }
            }
            .sheet(item: $importFile) { file in
                ImportView(url: file.url)
            }
            .sheet(isPresented: $showingSyncSignIn) {
                SyncSignInView()
            }
            .confirmationDialog("Sign out of sync?", isPresented: $showingSignOutConfirmation, titleVisibility: .visible) {
                Button("Sign Out", role: .destructive) { sync.signOut() }
            } message: {
                Text("Your data stays on this phone but stops syncing with your other phones.")
            }
            .confirmationDialog("Erase synced data?", isPresented: $showingSyncedErase, titleVisibility: .visible) {
                Button("Erase Everywhere", role: .destructive) { viewModel.resetApp() }
                Button("Erase This Phone Only", role: .destructive) {
                    do {
                        try sync.eraseThisPhoneOnly()
                        viewModel.resetApp()
                    } catch {
                        viewModel.alert = AlertContent(error: error, fallbackTitle: "Reset Failed")
                    }
                }
            } message: {
                Text("Erase Everywhere deletes your data from this phone, your account and your other phones. Erase This Phone Only signs out first, so your account keeps everything. This can't be undone.")
            }
            .sheet(item: $viewModel.exportFile) { file in
                ShareSheet(items: [file.url])
                    .presentationDetents([.medium, .large])
            }
            .alert("Erase all data?", isPresented: $viewModel.showingResetConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Erase Everything", role: .destructive) {
                    viewModel.resetApp()
                }
            } message: {
                Text("All accounts, transactions, budgets and settings will be deleted. This can't be undone.")
            }
            .alert($viewModel.alert)
        }
    }

    private var profileHeader: some View {
        HStack(spacing: 14) {
            Group {
                if initials.isEmpty {
                    Image(systemName: "person.fill")
                } else {
                    Text(initials)
                }
            }
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(Circle().fill(AppPalette.heroGradient))
            VStack(alignment: .leading, spacing: 2) {
                TextField("Your name", text: $userName)
                    .font(.headline)
                    .textContentType(.givenName)
                    .submitLabel(.done)
                Text("Used in your Dashboard greeting")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var initials: String {
        let letters = userName.split(separator: " ").prefix(2).compactMap(\.first)
        return String(letters).uppercased()
    }
}

/// Settings row label with a monochrome icon badge.
extension SettingsView {
    /// Turning cloud sync on, and what it's doing once it's on.
    @ViewBuilder
    var cloudSyncSection: some View {
        switch sync.status {
        case .unavailable:
            Section {
                SettingsLabel("Cloud sync", icon: "icloud.slash.fill")
            } header: {
                Text("Cloud sync")
            } footer: {
                Text("Cloud sync isn't set up in this build.")
            }
        case .signedOut:
            Section {
                Button {
                    showingSyncSignIn = true
                } label: {
                    LabeledContent {
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    } label: {
                        SettingsLabel("Turn On Sync", icon: "icloud.fill")
                    }
                }
            } header: {
                Text("Cloud sync")
            } footer: {
                Text("Back up your data and use it on your other phones, iPhone or Android.")
            }
        case let .needsFirstSync(user):
            Section {
                Button {
                    showingSyncSignIn = true
                } label: {
                    SettingsLabel("Finish turning on sync", icon: "icloud.and.arrow.up.fill")
                }
                Button("Sign Out", role: .destructive) { sync.signOut() }
            } header: {
                Text("Cloud sync")
            } footer: {
                Text("Signed in as \(user.email ?? "your account"). Choose how this phone's data and your account's come together.")
            }
        case let .on(user, pending, lastSynced, error, isSyncing):
            Section {
                LabeledContent {
                    Text("On")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(AppPalette.muted))
                } label: {
                    SettingsLabel(user.email ?? "Signed in", icon: "checkmark.icloud.fill")
                }
                LabeledContent {
                    Text(syncDetail(pending: pending, lastSynced: lastSynced, error: error))
                        .foregroundStyle(error == nil ? .secondary : AppPalette.warning)
                        .multilineTextAlignment(.trailing)
                } label: {
                    SettingsLabel(error == nil ? (pending > 0 ? "Waiting to upload" : "Last synced") : "Sync paused", icon: "arrow.triangle.2.circlepath")
                }
                Button {
                    sync.syncNow()
                } label: {
                    HStack {
                        SettingsLabel(isSyncing ? "Syncing…" : "Sync Now", icon: "arrow.clockwise.icloud.fill")
                        if isSyncing {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(isSyncing)
                Button("Sign Out", role: .destructive) { showingSignOutConfirmation = true }
            } header: {
                Text("Cloud sync")
            }
        }
    }

    private func syncDetail(pending: Int, lastSynced: Date?, error: String?) -> String {
        if let error { return error }
        if pending > 0 { return pending == 1 ? "1 change" : "\(pending) changes" }
        guard let lastSynced else { return "Not yet" }
        return lastSynced.formatted(.relative(presentation: .named))
    }
}

private struct SettingsLabel: View {
    let title: String
    let icon: String

    init(_ title: String, icon: String) {
        self.title = title
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(systemName: icon, size: 30)
            Text(title)
                .foregroundStyle(.primary)
        }
    }
}
