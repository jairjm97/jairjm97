import Foundation
import Observation

/// Guarda las suscripciones en un archivo JSON dentro de la app.
@Observable
final class Store {
    private(set) var subs: [Subscription] = []
    private(set) var isDemo = false
    var errorText: String?

    @ObservationIgnored private let url: URL

    init(url: URL = URL.documentsDirectory.appending(path: "suscripciones.json")) {
        self.url = url
        load()
        if ProcessInfo.processInfo.arguments.contains("-demo") { startDemo() }
    }

    var showsCode: Bool { Set(subs.map(\.currency)).count > 1 }
    var mainCurrency: String {
        Dictionary(grouping: subs, by: \.currency)
            .max { ($0.value.count, $1.key) < ($1.value.count, $0.key) }?.key ?? Money.defaultCurrency
    }

    func charges(from a: Day, to b: Day) -> [Charge] {
        subs.flatMap { s in s.charges(from: a, to: b).map { Charge(sub: s, day: $0) } }
            .sorted { ($0.day.n, $0.sub.name) < ($1.day.n, $1.sub.name) }
    }

    func save(_ s: Subscription) {
        if let i = subs.firstIndex(where: { $0.id == s.id }) { subs[i] = s } else { subs.append(s) }
        persist()
    }

    func delete(_ s: Subscription) {
        subs.removeAll { $0.id == s.id }
        persist()
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: url.path) else { subs = []; return }
        do {
            subs = try JSONDecoder().decode([Subscription].self, from: Data(contentsOf: url))
        } catch {
            // No se pisa un archivo ilegible: queda una copia aparte.
            subs = []
            let copy = url.deletingPathExtension().appendingPathExtension("\(Int(Date.now.timeIntervalSince1970)).bak")
            try? FileManager.default.copyItem(at: url, to: copy)
            errorText = "No se pudieron leer tus datos. Se guardó una copia del archivo."
        }
    }

    private func persist() {
        guard !isDemo else { return }
        do {
            try JSONEncoder().encode(subs).write(to: url, options: .atomic)
        } catch {
            errorText = "No se pudo guardar: \(error.localizedDescription)"
        }
        syncReminders()
    }

    func syncReminders() {
        guard !isDemo else { return }
        let list = subs
        Task { await Reminders.shared.sync(list) }
    }

    // MARK: Ejemplo, solo en memoria

    func startDemo() {
        isDemo = true
        let t = Day.today, c = Money.defaultCurrency
        func make(_ n: String, _ p: Decimal, _ off: Int, _ cy: Cycle = .month, trial: Bool = false) -> Subscription {
            let d = t + off
            return Subscription(name: n, price: p, currency: c, cycle: cy, anchor: off > 0 && !trial ? d.adding(months: -1) : d, isTrial: trial)
        }
        subs = [make("Netflix", 15.5, -6), make("Spotify", 11, 2), make("iCloud+", 3, 5), make("Gimnasio", 35, -12),
                make("Internet", 42, 9), make("Dominio web", 14, 20, .year), make("ChatGPT", 20, 4, trial: true), make("Revista", 6, 1, .twoWeeks)]
    }

    func endDemo() {
        isDemo = false
        load()
    }
}
