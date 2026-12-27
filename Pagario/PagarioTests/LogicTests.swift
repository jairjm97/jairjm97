import XCTest
@testable import Pagario

final class LogicTests: XCTestCase {
    private func sub(_ a: Day, _ c: Cycle = .month, remind: Int? = 1) -> Subscription {
        Subscription(name: "X", price: 10, currency: "USD", cycle: c, anchor: a, remindBefore: remind)
    }

    func testDayArithmetic() {
        XCTAssertEqual(Day(1970, 1, 1).n, 0)
        XCTAssertEqual(Day(2026, 13, 1), Day(2027, 1, 1))
        XCTAssertEqual(Day(2026, 13, 0), Day(2026, 12, 31))
        XCTAssertEqual(Day(2027, 1, 15).adding(months: -1), Day(2026, 12, 15))
        XCTAssertEqual(Day(local: Day(2026, 12, 27).localDate), Day(2026, 12, 27))
    }

    func testMonthBounds() {
        XCTAssertEqual(Day(2028, 2, 17).monthStart, Day(2028, 2, 1))
        XCTAssertEqual(Day(2028, 2, 17).monthEnd, Day(2028, 2, 29))
    }

    func testMonthEndIsClamped() {
        XCTAssertEqual(sub(Day(2026, 1, 31)).charges(from: Day(2026, 2, 1), to: Day(2026, 4, 30)),
                       [Day(2026, 2, 28), Day(2026, 3, 31), Day(2026, 4, 30)])
        XCTAssertEqual(sub(Day(2024, 2, 29), .year).charges(from: Day(2027, 1, 1), to: Day(2028, 12, 31)),
                       [Day(2027, 2, 28), Day(2028, 2, 29)])
    }

    func testCycles() {
        XCTAssertEqual(sub(Day(2026, 12, 1), .twoWeeks).charges(from: Day(2026, 12, 10), to: Day(2027, 1, 1)),
                       [Day(2026, 12, 15), Day(2026, 12, 29)])
        XCTAssertEqual(sub(Day(2026, 11, 30), .quarter).charges(from: Day(2026, 12, 1), to: Day(2027, 6, 1)),
                       [Day(2027, 2, 28), Day(2027, 5, 30)])
        XCTAssertEqual(sub(Day(2027, 3, 5)).charges(from: Day(2026, 12, 1), to: Day(2027, 2, 28)), [])
        XCTAssertEqual(sub(Day(2027, 3, 5), .week).charges(from: Day(2026, 12, 1), to: Day(2027, 3, 12)),
                       [Day(2027, 3, 5), Day(2027, 3, 12)])
        var paused = sub(Day(2026, 1, 1)); paused.isPaused = true
        XCTAssertNil(paused.nextCharge(from: Day(2026, 1, 1)))
    }

    func testPriceParsing() {
        XCTAssertEqual(Money.parse("9.99"), Decimal(string: "9.99"))
        XCTAssertEqual(Money.parse("9,99"), Decimal(string: "9.99"))
        XCTAssertEqual(Money.parse("1.299,50"), Decimal(string: "1299.5"))
        XCTAssertEqual(Money.parse("1,299.50"), Decimal(string: "1299.5"))
        XCTAssertEqual(Money.parse("15,000"), 15000)
        XCTAssertNil(Money.parse("abc"))
        XCTAssertNil(Money.parse("."))
    }

    func testReminders() {
        let now = Day(2026, 12, 27).localDate.addingTimeInterval(12 * 3600)
        let plan = Reminders.plan([sub(Day(2026, 12, 28)), sub(Day(2026, 12, 30), .year, remind: 3), sub(Day(2027, 1, 2), .year, remind: 3)], now: now)
        // Los avisos de hoy a las 9:00 ya pasaron; el primero es el del 30 de diciembre.
        XCTAssertEqual(plan.first?.fire, DateComponents(year: 2026, month: 12, day: 30, hour: 9))
        XCTAssertEqual(Reminders.plan([sub(Day(2026, 12, 28), .week)], now: now).count, Reminders.limit)
        XCTAssertTrue(Reminders.plan([sub(Day(2026, 12, 30), remind: nil)], now: now).isEmpty)
    }

    func testStorePersistsAndDemoDoesNot() throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let s = sub(Day(2026, 12, 28), remind: nil)
        let a = Store(url: url)
        a.save(s)
        XCTAssertEqual(Store(url: url).subs, [s])
        a.startDemo()
        a.delete(a.subs[0])
        a.endDemo()
        XCTAssertEqual(a.subs, [s])
        a.delete(s)
        XCTAssertEqual(Store(url: url).subs, [])
    }
}
