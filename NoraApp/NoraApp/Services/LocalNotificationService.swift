//
//  LocalNotificationService.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import Foundation
import UserNotifications

enum LocalNotificationSchedulingResult: Equatable {
    case scheduled
    case skipped
    case permissionDenied
    case missingDate
    case pastDate
}

struct LocalNotificationService {
    private let center: UNUserNotificationCenter
    private let calendar: Calendar

    init(
        center: UNUserNotificationCenter = .current(),
        calendar: Calendar = .current
    ) {
        self.center = center
        self.calendar = calendar
    }

    func scheduleFixedExpense(_ fixedExpense: FixedExpense) async -> LocalNotificationSchedulingResult {
        cancelFixedExpense(id: fixedExpense.id)

        guard fixedExpense.notificationsEnabled, fixedExpense.status == .active else {
            return .skipped
        }

        guard let day = fixedExpense.expectedDayOfMonth else {
            return .missingDate
        }

        guard await ensureAuthorization() else {
            return .permissionDenied
        }

        var dateComponents = DateComponents()
        dateComponents.calendar = calendar
        dateComponents.day = day
        dateComponents.hour = 9
        dateComponents.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(
            identifier: fixedExpenseIdentifier(id: fixedExpense.id),
            content: reminderContent(),
            trigger: trigger
        )

        return await add(request)
    }

    func scheduleFutureExpense(_ futureExpense: FutureExpense) async -> LocalNotificationSchedulingResult {
        cancelFutureExpense(id: futureExpense.id)

        guard futureExpense.notificationsEnabled, futureExpense.status == .planned else {
            return .skipped
        }

        guard let notificationDate = morningDate(from: futureExpense.expectedDate), notificationDate > .now else {
            return .pastDate
        }

        guard await ensureAuthorization() else {
            return .permissionDenied
        }

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: notificationDate),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: futureExpenseIdentifier(id: futureExpense.id),
            content: reminderContent(),
            trigger: trigger
        )

        return await add(request)
    }

    func scheduleGoal(_ goal: Goal) async -> LocalNotificationSchedulingResult {
        cancelGoal(id: goal.id)

        guard goal.notificationsEnabled, goal.status == .active else {
            return .skipped
        }

        guard let targetDate = goal.targetDate else {
            return .missingDate
        }

        guard let notificationDate = morningDate(from: targetDate), notificationDate > .now else {
            return .pastDate
        }

        guard await ensureAuthorization() else {
            return .permissionDenied
        }

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: notificationDate),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: goalIdentifier(id: goal.id),
            content: reminderContent(),
            trigger: trigger
        )

        return await add(request)
    }

    func cancelFixedExpense(id: UUID) {
        cancel(fixedExpenseIdentifier(id: id))
    }

    func cancelFutureExpense(id: UUID) {
        cancel(futureExpenseIdentifier(id: id))
    }

    func cancelGoal(id: UUID) {
        cancel(goalIdentifier(id: id))
    }

    private func cancel(_ identifier: String) {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    func cancelAllNoraNotifications() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    func requestAuthorizationIfNeeded() async -> Bool {
        await ensureAuthorization()
    }

    private func ensureAuthorization() async -> Bool {
        let settings = await center.notificationSettings()

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) == true
        @unknown default:
            return false
        }
    }

    private func add(_ request: UNNotificationRequest) async -> LocalNotificationSchedulingResult {
        do {
            try await center.add(request)
            return .scheduled
        } catch {
            return .permissionDenied
        }
    }

    func reminderContent() -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Pocketly"
        content.body = "Hai un promemoria per oggi. Apri l’app per i dettagli."
        content.sound = .default
        return content
    }

    private func morningDate(from date: Date) -> Date? {
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = 9
        components.minute = 0
        return calendar.date(from: components)
    }

    private func fixedExpenseIdentifier(id: UUID) -> String {
        "fixedExpense_\(id.uuidString)"
    }

    private func futureExpenseIdentifier(id: UUID) -> String {
        "futureExpense_\(id.uuidString)"
    }

    private func goalIdentifier(id: UUID) -> String {
        "goal_\(id.uuidString)"
    }
}
