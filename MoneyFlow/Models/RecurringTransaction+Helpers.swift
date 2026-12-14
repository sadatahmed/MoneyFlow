//
//  RecurringTransaction+Helpers.swift
//  MoneyFlow
//

import Foundation

/// Scheduling maths for a repeating transaction.
///
/// The original transaction is the first occurrence (on `startDate`). Later occurrences fall
/// every `frequency` after it and stop after `endDate`, if there is one.
extension RecurringTransaction {
    var wrappedFrequency: RecurringFrequency {
        RecurringFrequency(rawValue: frequency ?? "") ?? .monthly
    }

    /// The first occurrence; repeats are counted from here.
    var anchorDate: Date { startDate ?? transaction?.date ?? Date() }

    /// Repeat dates strictly after `lower` and up to and including `upper`, oldest first.
    func dueDates(after lower: Date, through upper: Date, calendar: Calendar = .current) -> [Date] {
        var dates: [Date] = []
        var count = firstCount(after: lower, calendar: calendar)
        while let date = wrappedFrequency.occurrence(count, after: anchorDate, calendar: calendar), date <= upper {
            if let endDate, date > endDate { break }
            if date > lower { dates.append(date) }
            count += 1
            if dates.count > 1_000 { break } // Safety net for very old daily schedules.
        }
        return dates
    }

    /// The next repeat after `date`, or `nil` once the schedule has ended.
    func nextOccurrence(after date: Date = Date(), calendar: Calendar = .current) -> Date? {
        var count = firstCount(after: date, calendar: calendar)
        while let next = wrappedFrequency.occurrence(count, after: anchorDate, calendar: calendar) {
            if let endDate, next > endDate { return nil }
            if next > date { return next }
            count += 1
        }
        return nil
    }

    /// Skips straight to roughly the right repeat instead of walking from the anchor.
    private func firstCount(after date: Date, calendar: Calendar) -> Int {
        let component = wrappedFrequency.calendarComponent
        let elapsed = calendar.dateComponents([component], from: anchorDate, to: date).value(for: component) ?? 0
        return Swift.max(1, elapsed)
    }
}
