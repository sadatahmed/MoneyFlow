//
//  SyncEngine.swift
//  MoneyFlow
//

import Combine
import CoreData
import FirebaseFirestore

/// Where cloud sync stands, for Settings.
enum SyncStatus: Equatable {
    /// This build has no Firebase configuration.
    case unavailable
    case signedOut
    /// Signed in, but this phone hasn't chosen how to combine its data with the account's yet.
    case needsFirstSync(SyncUser)
    case on(SyncUser, pendingChanges: Int, lastSyncedAt: Date?, error: String?, isSyncing: Bool)
}

/// What turning sync on will do, worked out before asking anything.
enum FirstSyncPlan {
    /// The account is empty: upload this phone's data.
    case upload(localTransactions: Int)
    /// This phone is empty: download the account's data.
    case download(cloudTransactions: Int)
    /// Both have data: ask whether to combine them or use the account's.
    case choose(localTransactions: Int, cloudTransactions: Int)
}

enum FirstSyncChoice { case upload, useCloud, combine }

/// Keeps Core Data and the signed-in person's Firestore data in step, in the same format as the
/// Android app, so iPhones and Android phones can share one account.
///
/// Core Data stays the source of truth: screens never wait on the network.
/// - Up: every saved change to a synced row is queued (`SyncTracker`); this engine uploads it.
/// - Down: Firestore listeners deliver changes from other phones; they're saved with tracking off.
/// - Balances: accounts carry an opening balance; each phone rebuilds the balance as opening +
///   its transactions, so two phones adding spending offline still agree afterwards.
/// - Conflicts: a row changed here and not yet uploaded wins; otherwise the latest upload wins.
@MainActor
final class SyncEngine: ObservableObject {
    static let shared = SyncEngine()

    @Published private(set) var status: SyncStatus = .unavailable

    private let context: NSManagedObjectContext
    private let auth = AuthService.shared
    private var firestore: Firestore? { FirebaseBootstrap.isConfigured ? Firestore.firestore() : nil }
    private var cancellables = Set<AnyCancellable>()
    private var listeners: [ListenerRegistration] = []
    private var sessionUID: String?
    private var uploadTask: Task<Void, Never>?
    private var settingsTask: Task<Void, Never>?
    /// The settings waiting to upload. Saving sync state also changes UserDefaults, so without this
    /// every such save would restart the countdown and the upload would never happen.
    private var settingsInFlight: String?
    private var lastError: String? { didSet { refreshStatus() } }
    private var isSyncing = false { didSet { refreshStatus() } }

    private static let batchSize = 400
    private static let uploadDelay: UInt64 = 800_000_000
    private static let settingsDelay: UInt64 = 1_500_000_000

    init(context: NSManagedObjectContext = PersistenceController.shared.viewContext) {
        self.context = context
    }

    /// Called once at launch: syncs whenever someone is signed in and set up.
    func start() {
        SyncTracker.shared.install(on: context)
        SyncIdentity.backfill(in: context)
        guard auth.isAvailable else { status = .unavailable; return }
        auth.start()
        auth.$user
            .removeDuplicates()
            .sink { [weak self] _ in self?.userChanged() }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: .NSManagedObjectContextDidSave, object: context)
            .sink { [weak self] _ in self?.localDataSaved() }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.localSettingsChanged() }
            .store(in: &cancellables)
        userChanged()
    }

    /// Re-reads the cloud and retries uploads, e.g. after an error.
    func syncNow() {
        guard let uid = sessionUID else { return }
        lastError = nil
        isSyncing = true
        stopSession()
        startSession(uid)
        Task {
            let finished = await withTimeout(seconds: 20) { await self.uploadPending(uid) }
            if finished && self.lastError == nil {
                SyncPreferences.lastSyncedAt = Date()
            } else if !finished {
                self.lastError = "Couldn't reach the cloud. Changes will upload when you're online."
            }
            self.isSyncing = false
        }
    }

    // MARK: - Turning sync on

    func planFirstSync() async throws -> FirstSyncPlan {
        guard let uid = auth.user?.uid else { throw SyncAuthError("Sign in first.") }
        let cloudAccounts: Int
        let cloudTransactions: Int
        do {
            cloudAccounts = try await cloudCount(uid, .accounts)
            cloudTransactions = try await cloudCount(uid, .transactions)
        } catch {
            throw SyncAuthError("Couldn't reach your account. Check your internet connection and try again.")
        }
        let localTransactions = (try? context.count(for: Transaction.fetchRequest())) ?? 0
        let localAccounts = (try? context.count(for: Account.fetchRequest())) ?? 0
        if cloudAccounts + cloudTransactions == 0 { return .upload(localTransactions: localTransactions) }
        if localAccounts + localTransactions == 0 { return .download(cloudTransactions: cloudTransactions) }
        return .choose(localTransactions: localTransactions, cloudTransactions: cloudTransactions)
    }

    func completeFirstSync(_ choice: FirstSyncChoice) async throws {
        guard let uid = auth.user?.uid else { throw SyncAuthError("Sign in first.") }
        switch choice {
        case .upload:
            SyncTracker.clearOutbox(in: context)
            SyncTracker.queueEverything(in: context)
            try context.saveOrRollback()
            SyncPreferences.syncedSettings = nil
            SyncPreferences.settingsPending = true
        case .useCloud:
            let cloud = try await fetchAll(uid)
            try replaceWithCloud(uid, cloud)
            try await adoptCloudSettings(uid)
        case .combine:
            let cloud = try await fetchAll(uid)
            try combineWithCloud(uid, cloud)
            try await adoptCloudSettings(uid)
        }
        lastError = nil
        SyncPreferences.setupUID = uid
        userChanged()
    }

    /// Stops syncing. Everything stays on this phone.
    func signOut() {
        auth.signOut()
        SyncPreferences.clearSetUp()
        userChanged()
    }

    /// Erases this phone only, then signs out so the empty phone isn't synced over the account.
    func eraseThisPhoneOnly() throws {
        signOut()
        SyncTracker.shared.isApplying = true
        defer { SyncTracker.shared.isApplying = false }
        try PersistenceController.shared.deleteAllData()
        SyncTracker.clearOutbox(in: context)
        try context.saveOrRollback()
    }

    // MARK: - State

    private func userChanged() {
        let user = auth.user
        if let user, user.uid == SyncPreferences.setupUID {
            if sessionUID != user.uid { stopSession(); startSession(user.uid) }
        } else {
            stopSession()
        }
        refreshStatus()
    }

    private func refreshStatus() {
        guard auth.isAvailable else { status = .unavailable; return }
        guard let user = auth.user else { status = .signedOut; return }
        guard user.uid == SyncPreferences.setupUID else { status = .needsFirstSync(user); return }
        status = .on(
            user,
            pendingChanges: SyncTracker.pendingCount(in: context),
            lastSyncedAt: SyncPreferences.lastSyncedAt,
            error: lastError,
            isSyncing: isSyncing
        )
    }

    // MARK: - Session

    private func startSession(_ uid: String) {
        sessionUID = uid
        guard let store = firestore else { return }

        listeners.append(settingsDocument(uid).addSnapshotListener { [weak self] snapshot, error in
            Task { @MainActor in
                guard let self, error == nil, let snapshot, snapshot.exists, !snapshot.metadata.hasPendingWrites,
                      !SyncPreferences.settingsPending else { return }
                self.applyRemoteSettings(SharedSettings(document: snapshot))
            }
        })

        for table in SyncedTable.allCases {
            let millis = SyncPreferences.watermark(uid, table)
            let since = Timestamp(seconds: millis / 1000, nanoseconds: Int32((millis % 1000) * 1_000_000))
            let registration = collection(store, uid, table)
                .whereField(SyncDocuments.updatedAt, isGreaterThan: since)
                .addSnapshotListener { [weak self] snapshot, error in
                    Task { @MainActor in
                        guard let self else { return }
                        if error != nil {
                            self.lastError = "Couldn't download changes. Check your connection."
                            return
                        }
                        let docs = (snapshot?.documentChanges ?? [])
                            .filter { $0.type != .removed }
                            .map(\.document)
                            .filter { !$0.metadata.hasPendingWrites }
                        if !docs.isEmpty { self.applyRemote(uid, table, docs) }
                    }
                }
            listeners.append(registration)
        }
        scheduleUpload()
        localSettingsChanged()
    }

    private func stopSession() {
        listeners.forEach { $0.remove() }
        listeners = []
        uploadTask?.cancel()
        settingsTask?.cancel()
        settingsInFlight = nil
        sessionUID = nil
    }

    private func localDataSaved() {
        refreshStatus()
        if !SyncTracker.shared.isApplying { scheduleUpload() }
    }

    private func scheduleUpload() {
        guard let uid = sessionUID, SyncTracker.pendingCount(in: context) > 0 else { return }
        uploadTask?.cancel()
        uploadTask = Task {
            try? await Task.sleep(nanoseconds: Self.uploadDelay)
            guard !Task.isCancelled else { return }
            await uploadPending(uid)
        }
    }

    private func uploadPending(_ uid: String) async {
        guard let store = firestore else { return }
        do {
            while true {
                let request: NSFetchRequest<SyncOutbox> = SyncOutbox.fetchRequest()
                request.sortDescriptors = [NSSortDescriptor(keyPath: \SyncOutbox.queuedAt, ascending: true)]
                request.fetchLimit = Self.batchSize
                let entries = try context.fetch(request)
                if entries.isEmpty { break }
                let snapshot = entries.map { ($0, $0.queuedAt) }
                let batch = store.batch()
                for entry in entries {
                    guard let table = SyncedTable(rawValue: entry.entityName ?? ""), let rowID = entry.rowID else { continue }
                    let ref = collection(store, uid, table).document(SyncIdentity.documentID(rowID))
                    batch.setData(SyncDocuments.document(for: table, rowID: rowID, in: context) ?? SyncDocuments.tombstone(), forDocument: ref)
                }
                try await batch.commit()
                // A row changed again while uploading stays queued for the next pass.
                for (entry, queuedAt) in snapshot where !entry.isDeleted && entry.queuedAt == queuedAt {
                    context.delete(entry)
                }
                try context.saveOrRollback()
                SyncPreferences.lastSyncedAt = Date()
                lastError = nil
            }
        } catch is CancellationError {
            return
        } catch {
            lastError = (error as NSError).localizedDescription.contains("PERMISSION_DENIED") || (error as NSError).code == 7
                ? "The cloud refused the upload. Check the Firestore security rules."
                : "Couldn't upload changes. They're saved on this phone and will upload later."
        }
        refreshStatus()
    }

    // MARK: - Applying downloaded changes

    private func applyRemote(_ uid: String, _ table: SyncedTable, _ docs: [DocumentSnapshot]) {
        SyncTracker.shared.isApplying = true
        defer { SyncTracker.shared.isApplying = false }
        let incoming = docs.filter { !SyncTracker.isPending(table, SyncIdentity.rowID(fromDocumentID: $0.documentID), in: context) }
        if table == .transactions {
            applyTransactions(incoming)
        } else {
            incoming.forEach { apply(table, $0) }
        }
        do {
            try context.saveOrRollback()
            if let newest = docs.compactMap({ ($0.get(SyncDocuments.updatedAt) as? Timestamp)?.millis }).max() {
                SyncPreferences.advanceWatermark(uid, table, to: newest)
            }
            SyncPreferences.lastSyncedAt = Date()
        } catch {
            lastError = "Couldn't save changes from the cloud."
        }
        refreshStatus()
    }

    /// Transactions move balances, so the affected accounts are rebuilt from their opening balance.
    private func applyTransactions(_ docs: [DocumentSnapshot]) {
        var openings: [NSManagedObjectID: (Account, Double)] = [:]
        func remember(_ account: Account?) {
            guard let account, openings[account.objectID] == nil else { return }
            openings[account.objectID] = (account, account.balance - SyncDocuments.transactionSum(account))
        }
        for doc in docs {
            remember((SyncDocuments.find(.transactions, SyncIdentity.rowID(fromDocumentID: doc.documentID), in: context) as? Transaction)?.account)
            if let accountID = doc.get("accountId") as? String {
                remember(SyncDocuments.find(.accounts, accountID, in: context) as? Account)
            }
        }
        docs.forEach { apply(.transactions, $0) }
        for (account, opening) in openings.values where !account.isDeleted {
            account.balance = opening + SyncDocuments.transactionSum(account)
        }
    }

    private func apply(_ table: SyncedTable, _ doc: DocumentSnapshot) {
        SyncDocuments.apply(table, doc, in: context)
    }

    // MARK: - First sync

    private func fetchAll(_ uid: String) async throws -> [SyncedTable: [DocumentSnapshot]] {
        guard let store = firestore else { throw SyncAuthError("Cloud sync isn't set up in this build.") }
        var result: [SyncedTable: [DocumentSnapshot]] = [:]
        do {
            for table in SyncedTable.allCases {
                let snapshot = try await collection(store, uid, table).getDocuments(source: .server)
                result[table] = snapshot.documents.filter { !SyncDocuments.isDeleted($0) }
            }
        } catch {
            throw SyncAuthError("Couldn't download your data. Check your internet connection and try again.")
        }
        return result
    }

    /// "Use the account's data": this phone becomes a copy of the account.
    private func replaceWithCloud(_ uid: String, _ cloud: [SyncedTable: [DocumentSnapshot]]) throws {
        SyncTracker.shared.isApplying = true
        defer { SyncTracker.shared.isApplying = false }
        try PersistenceController.shared.deleteAllData()
        applyAll(cloud)
        SyncTracker.clearOutbox(in: context)
        try context.saveOrRollback()
        SyncTracker.shared.isApplying = false
        // An account made before categories were synced may lack the built-in ones.
        CategoryRepository(context: context).seedDefaultCategories()
        recordWatermarks(uid, cloud)
    }

    /// "Combine both": the account's data plus whatever only this phone has. Accounts, categories
    /// and budgets with the same name are merged; transactions already in the account (same day,
    /// account, amount, category and note) aren't added twice.
    private func combineWithCloud(_ uid: String, _ cloud: [SyncedTable: [DocumentSnapshot]]) throws {
        SyncTracker.shared.isApplying = true
        defer { SyncTracker.shared.isApplying = false }

        // Same-named rows become the account's rows, so both phones' transactions end up together.
        func adopt(_ table: SyncedTable, key: String, localKey: (NSManagedObject) -> String?) {
            let request = NSFetchRequest<NSManagedObject>(entityName: table.entityName)
            let locals = (try? context.fetch(request)) ?? []
            for doc in cloud[table] ?? [] {
                guard let name = (doc.get(key) as? String)?.lowercased() else { continue }
                let cloudID = SyncIdentity.rowID(fromDocumentID: doc.documentID)
                for local in locals where localKey(local)?.lowercased() == name && (local.value(forKey: "syncID") as? String) != cloudID {
                    local.setValue(cloudID, forKey: "syncID")
                    break
                }
            }
        }
        adopt(.accounts, key: "name") { ($0 as? Account)?.name }
        adopt(.categories, key: "name") { ($0 as? Category)?.name }
        adopt(.budgets, key: "category") { ($0 as? Budget)?.category }

        // Drop this phone's copies of transactions the account already has.
        var cloudPrints: [String: Int] = [:]
        let cloudIDs = Set((cloud[.transactions] ?? []).map { SyncIdentity.rowID(fromDocumentID: $0.documentID) })
        for doc in cloud[.transactions] ?? [] { cloudPrints[SyncDocuments.fingerprint(doc), default: 0] += 1 }
        let goals = GoalRepository(context: context)
        for transaction in (try? context.fetch(Transaction.fetchRequest())) ?? [] {
            let print = SyncDocuments.fingerprint(transaction)
            if let left = cloudPrints[print], left > 0, !cloudIDs.contains(transaction.syncID ?? "") {
                cloudPrints[print] = left - 1
                goals.deleteEntries(forTransaction: transaction)
                transaction.account?.balance -= transaction.amount
                context.delete(transaction)
            }
        }

        applyAll(cloud)
        SyncTracker.clearOutbox(in: context)
        SyncTracker.queueEverything(in: context)
        try context.saveOrRollback()
        recordWatermarks(uid, cloud)
    }

    /// Applies a full download in order, then rebuilds every account balance from its opening balance.
    private func applyAll(_ cloud: [SyncedTable: [DocumentSnapshot]]) {
        var openings: [String: Double] = [:]
        for doc in cloud[.accounts] ?? [] {
            openings[SyncIdentity.rowID(fromDocumentID: doc.documentID)] = SyncDocuments.openingBalance(doc)
        }
        for table in SyncedTable.applyOrder {
            (cloud[table] ?? []).forEach { apply(table, $0) }
        }
        for account in (try? context.fetch(Account.fetchRequest())) ?? [] {
            guard let id = account.syncID, let opening = openings[id] else { continue }
            account.balance = opening + SyncDocuments.transactionSum(account)
        }
    }

    private func recordWatermarks(_ uid: String, _ cloud: [SyncedTable: [DocumentSnapshot]]) {
        for (table, docs) in cloud {
            if let newest = docs.compactMap({ ($0.get(SyncDocuments.updatedAt) as? Timestamp)?.millis }).max() {
                SyncPreferences.advanceWatermark(uid, table, to: newest)
            }
        }
    }

    // MARK: - Settings (name, currency, appearance, budget alerts)

    /// When joining an account that already has settings, they replace this phone's.
    private func adoptCloudSettings(_ uid: String) async throws {
        let snapshot: DocumentSnapshot
        do {
            snapshot = try await settingsDocument(uid).getDocument(source: .server)
        } catch {
            throw SyncAuthError("Couldn't download your settings. Check your internet connection and try again.")
        }
        if snapshot.exists {
            applyRemoteSettings(SharedSettings(document: snapshot))
        } else {
            SyncPreferences.syncedSettings = nil
            SyncPreferences.settingsPending = true
        }
    }

    /// Saves downloaded settings. Recorded as synced first, so saving them isn't seen as a local change.
    private func applyRemoteSettings(_ remote: SharedSettings) {
        SyncPreferences.syncedSettings = remote.encoded
        SyncPreferences.settingsPending = false
        if SharedSettings.current != remote { remote.save() }
    }

    /// Uploads settings changed on this phone; typing a name uploads once the person pauses.
    private func localSettingsChanged() {
        guard let uid = sessionUID else { return }
        let current = SharedSettings.current
        guard current.encoded != SyncPreferences.syncedSettings || SyncPreferences.settingsPending else { return }
        guard current.encoded != settingsInFlight else { return }
        settingsInFlight = current.encoded
        if !SyncPreferences.settingsPending { SyncPreferences.settingsPending = true }
        settingsTask?.cancel()
        settingsTask = Task {
            try? await Task.sleep(nanoseconds: Self.settingsDelay)
            guard !Task.isCancelled else { return }
            let latest = SharedSettings.current
            do {
                try await settingsDocument(uid).setData(latest.document)
                SyncPreferences.syncedSettings = latest.encoded
                SyncPreferences.settingsPending = false
                SyncPreferences.lastSyncedAt = Date()
                refreshStatus()
            } catch {
                lastError = "Couldn't upload settings. They'll upload later."
            }
            settingsInFlight = nil
        }
    }

    // MARK: - Firestore paths

    private func collection(_ store: Firestore, _ uid: String, _ table: SyncedTable) -> CollectionReference {
        store.collection("users").document(uid).collection(table.rawValue)
    }

    private func settingsDocument(_ uid: String) -> DocumentReference {
        Firestore.firestore().collection("users").document(uid).collection(SharedSettings.collection).document(SharedSettings.document)
    }

    private func cloudCount(_ uid: String, _ table: SyncedTable) async throws -> Int {
        guard let store = firestore else { return 0 }
        let snapshot = try await collection(store, uid, table)
            .whereField(SyncDocuments.deleted, isEqualTo: false)
            .count
            .getAggregation(source: .server)
        return snapshot.count.intValue
    }

    private func withTimeout(seconds: Double, _ work: @escaping @MainActor () async -> Void) async -> Bool {
        await withTaskGroup(of: Bool.self) { group in
            group.addTask { await work(); return true }
            group.addTask { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)); return false }
            let first = await group.next() ?? false
            group.cancelAll()
            return first
        }
    }
}

extension Timestamp {
    var millis: Int64 { seconds * 1000 + Int64(nanoseconds / 1_000_000) }
}

/// The preferences that follow the person to every phone: name, currency and appearance.
/// Stored in `users/{uid}/settings/preferences`, like on Android. Onboarding progress and budget
/// alerts (which need this phone's notification permission) stay per phone.
struct SharedSettings: Equatable {
    static let collection = "settings"
    static let document = "preferences"

    let userName: String
    let currencyCode: String
    let appearance: String
    let budgetAlertsEnabled: Bool

    static var current: SharedSettings {
        let defaults = UserDefaults.standard
        return SharedSettings(
            userName: defaults.string(forKey: AppStorageKeys.userName) ?? "",
            currencyCode: defaults.string(forKey: AppStorageKeys.currencyCode) ?? "",
            appearance: AppearanceMode(rawValue: defaults.string(forKey: AppStorageKeys.appearance) ?? "")?.rawValue ?? AppearanceMode.system.rawValue,
            budgetAlertsEnabled: defaults.bool(forKey: AppStorageKeys.budgetAlertsEnabled)
        )
    }

    init(userName: String, currencyCode: String, appearance: String, budgetAlertsEnabled: Bool) {
        self.userName = userName
        self.currencyCode = currencyCode
        self.appearance = appearance
        self.budgetAlertsEnabled = budgetAlertsEnabled
    }

    init(document: DocumentSnapshot) {
        userName = document.get("userName") as? String ?? ""
        currencyCode = document.get("currencyCode") as? String ?? ""
        appearance = AppearanceMode(rawValue: document.get("appearance") as? String ?? "")?.rawValue ?? AppearanceMode.system.rawValue
        // Settings saved by an older app version have no alerts field: keep this phone's choice.
        budgetAlertsEnabled = document.get("budgetAlertsEnabled") as? Bool
            ?? UserDefaults.standard.bool(forKey: AppStorageKeys.budgetAlertsEnabled)
    }

    var encoded: String { [userName, currencyCode, appearance, String(budgetAlertsEnabled)].joined(separator: "\u{1F}") }

    var document: [String: Any] {
        ["userName": userName, "currencyCode": currencyCode, "appearance": appearance,
         "budgetAlertsEnabled": budgetAlertsEnabled, SyncDocuments.updatedAt: FieldValue.serverTimestamp()]
    }

    func save() {
        let defaults = UserDefaults.standard
        defaults.set(userName, forKey: AppStorageKeys.userName)
        defaults.set(currencyCode, forKey: AppStorageKeys.currencyCode)
        defaults.set(appearance, forKey: AppStorageKeys.appearance)
        defaults.set(budgetAlertsEnabled, forKey: AppStorageKeys.budgetAlertsEnabled)
    }
}
