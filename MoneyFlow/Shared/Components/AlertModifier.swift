//
//  AlertModifier.swift
//  MoneyFlow
//

import SwiftUI

extension View {
    /// Shows a simple OK alert whenever `content` is non-nil, and clears it on dismiss.
    /// View models publish an `AlertContent?`; views bind it here.
    func alert(_ content: Binding<AlertContent?>) -> some View {
        alert(
            content.wrappedValue?.title ?? "",
            isPresented: Binding(
                get: { content.wrappedValue != nil },
                set: { if !$0 { content.wrappedValue = nil } }
            ),
            presenting: content.wrappedValue
        ) { _ in
            Button("OK", role: .cancel) { }
        } message: { alert in
            Text(alert.message)
        }
    }
}

extension Locale {
    /// Symbol shown in front of amount fields, e.g. "৳" or "$", for the chosen currency.
    static var currencySymbolForInput: String {
        CurrencySettings.formatter().currencySymbol ?? "$"
    }
}
