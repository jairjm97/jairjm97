import Foundation
import UserNotifications

/// Avisos locales: no hace falta servidor ni conexión.
actor Reminders {
    static let shared = Reminders()
    /// iOS conserva como máximo 64 avisos pendientes por app.
    static let limit = 60

    struct Plan: Equatable {
        let id: String, title: String, body: String, fire: DateComponents
    }

    private var pending: [Subscription]?
    private var running = false

    /// Los próximos avisos, a las 9:00, de más cercano a más lejano.
    static func plan(_ subs: [Subscription], now: Date = .now, calendar: Calendar = .current) -> [Plan] {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let today = Day(local: now, calendar: calendar)
        var out: [(Day, Plan)] = []
        for s in subs {
            guard let before = s.remindBefore else { continue }
            for day in s.charges(from: today, to: max(today, s.anchor) + 800).prefix(limit + 2) { // +2: los primeros avisos pueden haber pasado ya
                let on = Day(n: day.n - before), p = on.parts
                let fire = DateComponents(year: p.y, month: p.m, day: p.d, hour: 9)
                guard let date = gregorian.date(from: fire), date > now else { continue }
                let when = before == 0 ? "hoy" : before == 1 ? "mañana" : "en \(before) días"
                let trial = s.isTrial && day == s.anchor
                out.append((on, Plan(id: "\(s.id)-\(day.n)",
                                     title: trial ? "Termina la prueba de \(s.name)" : s.name,
                                     body: "Se cobra \(when): \(Money.text(s.price, s.currency))", fire: fire)))
            }
        }
        return out.sorted { ($0.0.n, $0.1.id) < ($1.0.n, $1.1.id) }.prefix(limit).map(\.1)
    }

    /// Reemplaza todos los avisos. Si llegan cambios a mitad, repite con los últimos.
    func sync(_ subs: [Subscription]) async {
        pending = subs
        guard !running else { return }
        running = true
        defer { running = false }
        while let list = pending {
            pending = nil
            let center = UNUserNotificationCenter.current()
            let plans = Self.plan(list)
            if !plans.isEmpty {
                guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { continue }
            }
            center.removeAllPendingNotificationRequests()
            for p in plans {
                let c = UNMutableNotificationContent()
                c.title = p.title
                c.body = p.body
                c.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: p.fire, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: p.id, content: c, trigger: trigger))
            }
        }
    }
}
