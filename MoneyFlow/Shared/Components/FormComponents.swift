//
//  FormComponents.swift
//  MoneyFlow
//
//  Building blocks shared by every form sheet, so adding, editing and transferring all look
//  and behave the same way.
//

import SwiftUI

/// Large, centred amount entry with the currency symbol in front.
/// Input is cleaned as it is typed: digits and one decimal separator, at most two decimals.
struct AmountField: View {
    @Binding var text: String
    var autoFocus = false
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(Locale.currencySymbolForInput)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField("0", text: $text)
                .font(.system(size: 54, weight: .bold))
                .keyboardType(.decimalPad)
                .focused($isFocused)
                .fixedSize()
                .onChange(of: text) { _, newValue in
                    let cleaned = AmountInput.sanitized(newValue)
                    if cleaned != newValue { text = cleaned }
                }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onAppear {
            if autoFocus {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { isFocused = true }
            }
        }
    }
}

/// A titled, rounded group of rows, like an inset-grouped list section.
struct FormCard<Content: View>: View {
    var title: String?
    var footer: String?
    let content: Content

    init(_ title: String? = nil, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                    .padding(.leading, 4)
            }
            VStack(spacing: 0) {
                content
            }
            .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
        }
    }
}

/// One row of a `FormCard`: icon, label and a trailing control.
struct FormRow<Trailing: View>: View {
    let icon: String
    let title: String
    let trailing: Trailing

    init(icon: String, title: String, @ViewBuilder trailing: () -> Trailing) {
        self.icon = icon
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(systemName: icon, size: 30)
            Text(title)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 54)
    }
}

/// Hairline between `FormRow`s, aligned with the row titles.
struct FormDivider: View {
    var body: some View {
        Divider().padding(.leading, 56)
    }
}

/// Menu-style trailing value for a `FormRow`.
struct MenuValueLabel: View {
    let text: String
    var isPlaceholder = false

    var body: some View {
        HStack(spacing: 4) {
            Text(text)
                .foregroundStyle(isPlaceholder ? .secondary : .primary)
                .lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
    }
}

/// Capsule toggle used for filters and small option sets.
struct ChoiceChip: View {
    let title: String
    var icon: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption.weight(.bold))
                }
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? AppPalette.inverseInk : AppPalette.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(isSelected ? AppPalette.ink : AppPalette.muted))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: isSelected)
    }
}

/// Square tile with an icon over a short label, used to pick a category or account type.
struct ChoiceTile: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
                    .frame(height: 22)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(isSelected ? AppPalette.inverseInk : AppPalette.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? AnyShapeStyle(AppPalette.ink) : AnyShapeStyle(Color.secondarySystemGroupedBackground))
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
        .animation(.snappy(duration: 0.2), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Full-width solid ink button for a sheet's main action.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(AppPalette.inverseInk)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(AppPalette.ink.opacity(isEnabled ? 1 : 0.25))
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Softer full-width button for secondary actions (Edit, Delete) in detail sheets.
struct SecondaryButtonStyle: ButtonStyle {
    var isDestructive = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isDestructive ? AppPalette.warning : AppPalette.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isDestructive ? AppPalette.warning.opacity(0.1) : AppPalette.muted)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension View {
    /// Pins a primary action button to the bottom of a form sheet, above the keyboard.
    func primaryAction(_ title: String, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        safeAreaInset(edge: .bottom) {
            Button(title, action: action)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!isEnabled)
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 8)
                .background(.bar)
        }
    }
}

// MARK: - Shared with the Android design

/// Uppercase caption above a group of options, e.g. "ACCOUNT".
struct FormSectionTitle: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .padding(.leading, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Small pill under an option's subtitle, e.g. "Default" or "Not enough balance".
struct OptionTag {
    let text: String
    var isWarning = false
}

/// One choice in a list of options: a large icon, a bold title, a plain-language subtitle and an
/// optional tag. The selected option gets a strong border and a check, so selection never depends
/// on colour alone. VoiceOver reads it as one selectable button.
struct OptionRow: View {
    let icon: String
    let title: String
    var subtitle: String?
    let isSelected: Bool
    var badge: String?
    var tag: OptionTag?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                IconBadge(systemName: icon, size: 52, filled: isSelected, largeGlyph: true, badge: badge)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(AppPalette.ink)
                        .lineLimit(1)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    if let tag {
                        let tint = tag.isWarning ? AppPalette.warning : AppPalette.ink
                        Text(tag.text)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .padding(.top, 3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(AppPalette.ink)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 76)
            .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(isSelected ? AppPalette.ink : .clear, lineWidth: 2)
            }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .animation(.easeOut(duration: 0.15), value: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Grey rounded pill showing a value, e.g. the date in a form row.
struct ValuePill: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .foregroundStyle(AppPalette.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(AppPalette.muted))
        }
        .buttonStyle(.plain)
    }
}

/// A date shown as a "10 Dec, 2026" pill that opens a calendar sheet, like the Android app.
struct DatePill: View {
    let title: String
    @Binding var date: Date
    var range: PartialRangeFrom<Date>?
    var upTo: PartialRangeThrough<Date>?
    @State private var isPicking = false
    @State private var draft = Date()

    var body: some View {
        ValuePill(text: date.appFormatted("d MMM, yyyy")) {
            draft = date
            isPicking = true
        }
        .accessibilityLabel("\(title), \(date.appFormatted("d MMMM yyyy"))")
        .sheet(isPresented: $isPicking) {
            NavigationStack {
                picker
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .padding(.horizontal)
                    .navigationTitle(title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { isPicking = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("OK") {
                                date = draft
                                isPicking = false
                            }
                        }
                    }
            }
            .presentationDetents([.medium])
        }
    }

    @ViewBuilder private var picker: some View {
        if let range {
            DatePicker(title, selection: $draft, in: range, displayedComponents: .date)
        } else if let upTo {
            DatePicker(title, selection: $draft, in: upTo, displayedComponents: .date)
        } else {
            DatePicker(title, selection: $draft, displayedComponents: .date)
        }
    }
}
