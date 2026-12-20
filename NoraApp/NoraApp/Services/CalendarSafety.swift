import Foundation

enum CalendarSafety {
    static let marker = "Creato da Pocketly."
    static func owned(title: String?, notes: String?) -> Bool {
        notes == marker && title?.hasPrefix("Pocketly — ") == true
    }

    static func next(day: Int, now: Date, calendar: Calendar) -> Date? {
        guard let month = calendar.dateInterval(of: .month, for: now)?.start else { return nil }
        for offset in 0...1 {
            guard let date = calendar.date(byAdding: .month, value: offset, to: month),
                  let due = RecurringSchedule.monthlyDueDate(day: day, inMonthOf: date, calendar: calendar),
                  let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: due) else { continue }
            if morning > now { return morning }
        }
        return nil
    }
}
