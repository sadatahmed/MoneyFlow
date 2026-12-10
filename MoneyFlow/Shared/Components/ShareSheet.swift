//
//  ShareSheet.swift
//  MoneyFlow
//

import SwiftUI
import UIKit

/// A file ready to hand to the system share sheet.
struct ShareableFile: Identifiable {
    let id = UUID()
    let url: URL
}

/// The system share sheet (Save to Files, AirDrop, Mail, …).
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
