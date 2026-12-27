import Foundation

/// Un día del calendario, sin hora ni zona horaria (días desde el 1/1/1970).
/// Así un cobro del día 5 sigue siendo del día 5 aunque viajes.
struct Day: Hashable, Comparable, Codable {
    var n: Int

    static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    init(n: Int) { self.n = n }

    /// Acepta meses y días fuera de rango: el día 0 es el último del mes anterior.
    init(_ y: Int, _ m: Int, _ d: Int) {
        let index = y * 12 + m - 1
        let year = Int((Double(index) / 12).rounded(.down))
        let first = Self.utc.date(from: DateComponents(year: year, month: index - year * 12 + 1, day: 1))!
        n = Int((first.timeIntervalSince1970 / 86400).rounded()) + d - 1
    }

    /// El día que marca el reloj de la persona.
    init(local date: Date, calendar: Calendar = .current) {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = calendar.timeZone
        let p = c.dateComponents([.year, .month, .day], from: date)
        self.init(p.year!, p.month!, p.day!)
    }

    static var today: Day { Day(local: .now) }

    var utcDate: Date { Date(timeIntervalSince1970: Double(n) * 86400) }
    var parts: (y: Int, m: Int, d: Int) {
        let p = Self.utc.dateComponents([.year, .month, .day], from: utcDate)
        return (p.year!, p.month!, p.day!)
    }
    /// Medianoche local de este día, para DatePicker.
    var localDate: Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        let p = parts
        return c.date(from: DateComponents(year: p.y, month: p.m, day: p.d))!
    }

    /// Suma meses; si el día no existe (31 de abril), usa el último del mes.
    func adding(months k: Int) -> Day {
        let p = parts
        let last = Day(p.y, p.m + k + 1, 0).parts.d
        return Day(p.y, p.m + k, min(p.d, last))
    }

    var monthStart: Day { let p = parts; return Day(p.y, p.m, 1) }
    var monthEnd: Day { let p = parts; return Day(p.y, p.m + 1, 0) }

    func text(_ template: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es")
        f.timeZone = Self.utc.timeZone
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: utcDate)
    }

    static func < (a: Day, b: Day) -> Bool { a.n < b.n }
    static func + (a: Day, k: Int) -> Day { Day(n: a.n + k) }
    static func - (a: Day, b: Day) -> Int { a.n - b.n }
}

enum Cycle: String, Codable, CaseIterable, Identifiable {
    case week, twoWeeks, month, twoMonths, quarter, halfYear, year, twoYears
    var id: Self { self }

    var label: String {
        switch self {
        case .week: "Cada semana"
        case .twoWeeks: "Cada 2 semanas"
        case .month: "Cada mes"
        case .twoMonths: "Cada 2 meses"
        case .quarter: "Cada 3 meses"
        case .halfYear: "Cada 6 meses"
        case .year: "Cada año"
        case .twoYears: "Cada 2 años"
        }
    }

    enum Step { case days(Int), months(Int) }
    var step: Step {
        switch self {
        case .week: .days(7)
        case .twoWeeks: .days(14)
        case .month: .months(1)
        case .twoMonths: .months(2)
        case .quarter: .months(3)
        case .halfYear: .months(6)
        case .year: .months(12)
        case .twoYears: .months(24)
        }
    }

    func perYear(_ price: Decimal) -> Decimal {
        switch step {
        case .days(let d): price * 52 * 7 / Decimal(d)
        case .months(let m): price * 12 / Decimal(m)
        }
    }
}

struct Subscription: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var price: Decimal
    var currency: String
    var cycle: Cycle = .month
    /// Fecha de un cobro conocido; los siguientes se calculan desde aquí.
    var anchor: Day
    /// Días de antelación del aviso; nil = sin aviso.
    var remindBefore: Int? = 1
    var isTrial = false
    var isPaused = false

    /// Cobros entre dos días, ambos incluidos.
    func charges(from a: Day, to b: Day) -> [Day] {
        guard !isPaused, a <= b else { return [] }
        var out: [Day] = []
        switch cycle.step {
        case .days(let s):
            var x = anchor + max(0, (a - anchor + s - 1) / s) * s
            while x <= b {
                if x >= a { out.append(x) }
                x = x + s
            }
        case .months(let s):
            let p = anchor.parts, q = a.parts
            var k = max(0, ((q.y - p.y) * 12 + q.m - p.m) / s)
            while true {
                let x = anchor.adding(months: k * s)
                if x > b { break }
                if x >= a { out.append(x) }
                k += 1
            }
        }
        return out
    }

    func nextCharge(from t: Day = .today) -> Day? {
        charges(from: t, to: max(t, anchor) + 800).first
    }
}

struct Charge: Identifiable, Hashable {
    let sub: Subscription
    let day: Day
    var id: String { "\(sub.id)-\(day.n)" }
}

enum Money {
    static let currencies = ["USD", "EUR", "MXN", "COP", "ARS", "CLP", "PEN", "DOP", "GTQ", "CRC", "UYU", "BOB", "PYG", "BRL", "GBP", "CAD"]

    static var defaultCurrency: String {
        if let saved = UserDefaults.standard.string(forKey: "currency"), currencies.contains(saved) { return saved }
        let c = Locale.current.currency?.identifier ?? "USD"
        return currencies.contains(c) ? c : "USD"
    }

    static func text(_ v: Decimal, _ code: String, showCode: Bool = false) -> String {
        v.formatted(.currency(code: code).presentation(showCode ? .isoCode : .narrow).locale(.current))
    }

    /// Entiende 9.99, 9,99, 1.299,50 y 1,299.50.
    static func parse(_ raw: String) -> Decimal? {
        let t = raw.filter { "0123456789.,".contains($0) }
        guard t.contains(where: \.isNumber) else { return nil }
        let digits = { (s: Substring) in String(s.filter(\.isNumber)) }
        if let i = t.lastIndex(where: { $0 == "." || $0 == "," }), t.distance(from: i, to: t.endIndex) <= 3 {
            return Decimal(string: "0" + digits(t[..<i]) + "." + digits(t[t.index(after: i)...]) + "0", locale: Locale(identifier: "en_US_POSIX"))
        }
        return Decimal(string: digits(t[...]))
    }

    /// Suma por moneda, sin convertir entre ellas. La principal va primero.
    static func totals(_ items: [(Decimal, String)], main: String) -> [(code: String, sum: Decimal)] {
        var d: [String: Decimal] = [main: 0]
        for (v, c) in items { d[c, default: 0] += v }
        return d.map { ($0.key, $0.value) }.sorted { ($0.0 == main ? "" : $0.0) < ($1.0 == main ? "" : $1.0) }
    }
}
