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
                    LabeledContent {
                        Menu {
                            Picker("Currency", selection: $currencyCode) {
                                Text("Device default (\(CurrencySettings.deviceCode))").tag("")
                                ForEach(CurrencyOption.all, id: \.self) { code in
                                    Text(CurrencyOption.title(for: code)).tag(code)
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(currencyCode.isEmpty ? "Device default (\(CurrencySettings.deviceCode))" : currencyCode)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption2.weight(.semibold))
                            }
                            .foregroundStyle(.primary)
                        }
                    } label: {
                        SettingsLabel("Currency", icon: "dollarsign.arrow.circlepath")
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
                        SettingsLabel("Budget alerts", icon: "bell.and.waves.left.and.right.fill")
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
                        showingImporter = true
                    } label: {
                        LabeledContent {
                            chevron
                        } label: {
                            SettingsLabel("Import from CSV", icon: "square.and.arrow.down.fill")
                        }
                    }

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
                        if syncIsOn { showingSyncedErase = true } else { viewModel.showingResetConfirmation = true }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 20))
                                .frame(width: 30, height: 30)
                            Text("Erase All Data")
                        }
                        .foregroundStyle(AppPalette.warning)
                    }
                } header: {
                    Text("Data")
                } footer: {
                    Text((syncIsOn ? "Stored on this device and synced to your account. " : "Everything is stored only on this device. ")
                         + "Import a CSV from your bank, a spreadsheet or a MoneyFlow export. Export opens in Sheets, Excel or any spreadsheet app.")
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
            .alert("Sign out of sync?", isPresented: $showingSignOutConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Sign Out", role: .destructive) { sync.signOut() }
            } message: {
                Text("Everything stays on this phone, but changes won't sync. When you sign in again, you can combine this phone's data with the account.")
            }
            .alert("Erase all data?", isPresented: $showingSyncedErase) {
                Button("Erase Everywhere", role: .destructive) { viewModel.resetApp() }
                Button("Erase This Phone Only", role: .destructive) {
                    do {
                        try sync.eraseThisPhoneOnly()
                        viewModel.resetApp()
                    } catch {
                        viewModel.alert = AlertContent(error: error, fallbackTitle: "Reset Failed")
                    }
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Erasing everywhere deletes your data from this phone, the account and every phone synced to it. Erasing this phone only keeps the account's copy and signs out of sync. This can't be undone.")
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
                .font(.system(.title3, weight: .bold))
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

extension SettingsView {
    /// Trailing chevron for rows that open something.
    var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.tertiary)
    }

    /// Cloud sync: an invitation when off, account and status when on.
    @ViewBuilder
    var cloudSyncSection: some View {
        switch sync.status {
        case .unavailable:
            Section {
                SettingsLabel("Not available", icon: "icloud.slash.fill")
            } header: {
                Text("Cloud Sync")
            } footer: {
                Text("This version of the app was built without cloud sync.")
            }
        case .signedOut:
            Section {
                VStack(spacing: 10) {
                    IconBadge(systemName: "icloud.fill", size: 56, filled: true, largeGlyph: true)
                    Text("Keep your money in sync")
                        .font(.headline)
                        .foregroundStyle(AppPalette.ink)
                    Text("See the same accounts and transactions on every phone you sign in to. Your data stays private to you.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Turn On Sync") { showingSyncSignIn = true }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        case let .needsFirstSync(user):
            Section {
                Button {
                    showingSyncSignIn = true
                } label: {
                    LabeledContent {
                        chevron
                    } label: {
                        SettingsLabel("Finish turning on sync", icon: "arrow.triangle.2.circlepath.icloud.fill")
                    }
                }
            } header: {
                Text("Cloud Sync")
            } footer: {
                Text("Signed in as \(user.label). Finish setting up to start syncing.")
            }
        case let .on(user, pending, lastSynced, error, isSyncing):
            Section {
                LabeledContent {
                    Text("On")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppPalette.inverseInk)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(AppPalette.ink))
                } label: {
                    SettingsLabel(user.label, icon: "person.fill")
                }
                LabeledContent {
                    Text(Self.syncDetail(pending: pending, lastSynced: lastSynced, error: error))
                        .foregroundStyle(error == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(AppPalette.warning))
                        .lineLimit(1)
                } label: {
                    SettingsLabel(Self.syncTitle(pending: pending, error: error),
                                  icon: pending > 0 ? "icloud.and.arrow.up.fill" : "checkmark.icloud.fill")
                }
                Button {
                    sync.syncNow()
                } label: {
                    HStack {
                        SettingsLabel(isSyncing ? "Syncing…" : "Sync Now", icon: "arrow.triangle.2.circlepath")
                        if isSyncing {
                            Spacer()
                            ProgressView()
                        }
                    }
                    .opacity(isSyncing ? 0.5 : 1)
                }
                .disabled(isSyncing)
                Button {
                    showingSignOutConfirmation = true
                } label: {
                    SettingsLabel("Sign Out", icon: "rectangle.portrait.and.arrow.right")
                }
            } header: {
                Text("Cloud Sync")
            } footer: {
                Text(Self.syncFooter(pending: pending, error: error))
            }
        }
    }

    private static func syncTitle(pending: Int, error: String?) -> String {
        if error != nil { return "Sync paused" }
        if pending > 0 { return "Waiting to upload" }
        return "Last synced"
    }

    private static func syncDetail(pending: Int, lastSynced: Date?, error: String?) -> String {
        if error != nil { return "Tap Sync Now" }
        if pending > 0 { return "\(pending) \(pending == 1 ? "change" : "changes")" }
        guard let lastSynced else { return "Not yet" }
        return relativeTime(lastSynced)
    }

    private static func syncFooter(pending: Int, error: String?) -> String {
        if let error { return error }
        if pending > 0 { return "Changes are saved on this phone and upload when you're online." }
        return "Your data is saved to your account and on this phone. Signing out keeps it here."
    }

    /// "Just now", "5 min ago", "Today, 9:41 am" or "3 Dec, 9:41 AM", like the Android app.
    private static func relativeTime(_ date: Date) -> String {
        let minutes = Int(Date().timeIntervalSince(date) / 60)
        if minutes < 1 { return "Just now" }
        if minutes < 60 { return "\(minutes) min ago" }
        if Calendar.current.isDateInToday(date) { return "Today, " + date.appFormatted("h:mm a").lowercased() }
        return date.appFormatted("d MMM, h:mm a")
    }
}

/// Settings row label with a monochrome icon badge.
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
