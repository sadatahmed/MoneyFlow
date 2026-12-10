//
//  MoneyFlowApp.swift
//  MoneyFlow
//
//  Created by Sadat Ahmed on 20/11/24.
//

import SwiftUI
import GoogleSignIn

@main
struct MoneyFlowApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let persistence = PersistenceController.shared

    init() {
        FirebaseBootstrap.configureIfPossible()
        // Before seeding, so the built-in categories get their shared cloud ids.
        SyncTracker.shared.install(on: persistence.viewContext)
        CategoryRepository(context: persistence.viewContext).seedDefaultCategories()
        BudgetAlertService.shared.configure()
        SyncEngine.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.managedObjectContext, persistence.viewContext)
                .onOpenURL { url in GIDSignIn.sharedInstance.handle(url) }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            // Record any salary, rent or subscription repeats that fell due while the app was closed.
            do {
                try TransactionRepository(context: persistence.viewContext).postDueRecurringTransactions()
            } catch {
                print("Couldn't post recurring transactions: \(error.localizedDescription)")
            }
        }
    }
}
