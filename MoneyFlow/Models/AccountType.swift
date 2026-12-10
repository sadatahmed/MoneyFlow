//
//  AccountType.swift
//  MoneyFlow
//

import Foundation

/// The kind of account. Stored in `Account.type`.
enum AccountType: String, CaseIterable, Identifiable {
    case checking
    case savings
    case credit
    case cash
    case investment

    init(stored value: String?) {
        self = AccountType(rawValue: value?.lowercased() ?? "") ?? .checking
    }

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var icon: String {
        switch self {
        case .checking: return "building.columns.fill"
        case .savings: return "banknote.fill"
        case .credit: return "creditcard.fill"
        case .cash: return "dollarsign.circle.fill"
        case .investment: return "chart.line.uptrend.xyaxis"
        }
    }

    /// One line explaining the type, so people pick the right one.
    var summary: String {
        switch self {
        case .checking: return "Everyday bank account for spending and salary"
        case .savings: return "Money you're setting aside"
        case .credit: return "A card where the balance is what you owe"
        case .cash: return "Cash in your wallet or at home"
        case .investment: return "DPS, savings certificates, stocks or funds"
        }
    }

    /// Credit accounts track money owed, so their balance can (and usually does) go below zero.
    var allowsNegativeBalance: Bool { self == .credit }
}

extension Account {
    var accountType: AccountType { AccountType(stored: type) }
    var wrappedName: String { name ?? "Unnamed Account" }
}
