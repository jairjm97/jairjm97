import SwiftUI

struct ContentView: View {
    enum Scope: Hashable { case month, all }
    enum Order: String, CaseIterable { case date = "Por fecha", price = "Por precio", name = "Por nombre" }

    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase
    @State private var today = Day.today
    @State private var month = Day.today
    @State private var selected: Day?
    @State private var scope = Scope.month
    @State private var order = Order.date
    @State private var editing: Subscription?
    @State private var deleted: Subscription?

    private var first: Day { let p = month.parts; return Day(p.y, p.m, 1) }
    private var last: Day { let p = month.parts; return Day(p.y, p.m + 1, 0) }
    private var isCurrent: Bool { first <= today && today <= last }
    private var monthCharges: [Charge] { store.charges(from: first, to: last) }

    var body: some View {
        NavigationStack {
            List {
                summary
                if store.isDemo { demoBanner }
                calendar
                if store.subs.isEmpty { start } else { rows }
            }
            .listStyle(.plain)
            .navigationTitle("Al día")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.brand, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Añadir", systemImage: "plus") { editing = blank() }
                }
            }
        }
        .tint(Color.primary)
        .sheet(item: $editing) { s in
            EditView(sub: s, isNew: !store.subs.contains { $0.id == s.id }, onDelete: remove)
        }
        .safeAreaInset(edge: .bottom) { undoBar }
        .alert("Al día", isPresented: Binding(get: { store.errorText != nil }, set: { if !$0 { store.errorText = nil } })) {
            Button("Entendido") {}
        } message: { Text(store.errorText ?? "") }
        .onChange(of: phase, initial: true) {
            guard phase == .active else { return }
            if today != .today { today = .today; month = today; selected = nil }
            if !store.subs.isEmpty { store.syncReminders() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            today = .today
        }
    }

    // MARK: Resumen

    private var summary: some View {
        let list = monthCharges
        let due = isCurrent ? list.filter { $0.day >= today } : list
        let name = first.text("MMMM")
        let dueT = totals(due.map { ($0.sub.price, $0.sub.currency) })
        let monthT = totals(list.map { ($0.sub.price, $0.sub.currency) })
        let yearT = totals(store.subs.filter { !$0.isPaused }.map { ($0.cycle.perYear($0.price), $0.currency) })
        return VStack(alignment: .leading, spacing: 2) {
            Text(isCurrent ? "Por pagar en \(name)" : last < today ? "Cobrado en \(name)" : "Se cobrará en \(name)")
                .font(.headline)
            Text(dueT[0])
                .font(.system(size: 60, weight: .heavy)).fontWidth(.expanded)
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
                .accessibilityIdentifier("total")
            ForEach(dueT.dropFirst(), id: \.self) { Text("+ \($0)").font(.headline) }
            HStack(alignment: .top, spacing: 28) {
                fact("Total de \(name)", monthT)
                fact("Al año", yearT)
            }
            .padding(.top, 14)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .listRowBackground(Color.brand)
        .listRowSeparator(.hidden)
    }

    private func fact(_ title: String, _ values: [String]) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.subheadline)
            ForEach(values, id: \.self) { Text($0).font(.title3.bold()).monospacedDigit() }
        }
        .accessibilityElement(children: .combine)
    }

    private func totals(_ v: [(Decimal, String)]) -> [String] {
        Money.totals(v, main: store.mainCurrency).map { Money.text($0.sum, $0.code, showCode: store.showsCode) }
    }

    private var demoBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Estás viendo un ejemplo con precios inventados. Nada de esto se guarda.").font(.subheadline)
            Button("Empezar con las mías") { deleted = nil; selected = nil; store.endDemo() }
                .buttonStyle(.bordered)
        }
        .listRowSeparator(.hidden)
    }

    // MARK: Calendario

    private var calendar: some View {
        let byDay = Dictionary(grouping: monthCharges, by: \.day)
        let offset = (Day.utc.component(.weekday, from: first.utcDate) + 5) % 7
        let count = (offset + (last - first) + 7) / 7 * 7
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        return VStack(spacing: 8) {
            HStack(spacing: 4) {
                Text(first.text("MMMM").capitalized + " " + String(first.parts.y))
                    .font(.title2.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                if !isCurrent { Button("Hoy") { move(to: today) }.frame(minHeight: 44).padding(.horizontal, 6) }
                Button { move(to: first.adding(months: -1)) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                    .accessibilityLabel("Mes anterior")
                Button { move(to: first.adding(months: 1)) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                    .accessibilityLabel("Mes siguiente")
            }
            .buttonStyle(.borderless)
            HStack(spacing: 0) {
                ForEach(["Lu", "Ma", "Mi", "Ju", "Vi", "Sá", "Do"], id: \.self) { d in
                    Text(d).font(.footnote.weight(.semibold))
                        .foregroundStyle(d == "Do" ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            Rectangle().frame(height: 3)
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(0..<count, id: \.self) { i in
                    let day = first + (i - offset)
                    if day < first || day > last {
                        Color.clear.frame(height: 58)
                    } else {
                        cell(day, byDay[day] ?? [], sunday: i % 7 == 6)
                    }
                }
            }
        }
        .listRowSeparator(.hidden)
    }

    private func cell(_ day: Day, _ list: [Charge], sunday: Bool) -> some View {
        Button {
            selected = selected == day ? nil : day
            scope = .month
        } label: {
            VStack(spacing: 4) {
                Text("\(day.parts.d)")
                    .font(.system(size: 17, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(day == today ? AnyShapeStyle(.white) : sunday ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                    .padding(.horizontal, 6)
                    .background(day == today ? Color.brand : .clear, in: RoundedRectangle(cornerRadius: 4))
                HStack(spacing: 2) {
                    if let c = list.first { ServiceIcon(name: c.sub.name, size: 20) }
                    if list.count == 2 { ServiceIcon(name: list[1].sub.name, size: 20) }
                    if list.count > 2 { Text("+\(list.count - 1)").font(.system(size: 13, weight: .bold)) }
                }
                .frame(height: 20)
                .opacity(day < today ? 0.45 : 1)
            }
            .frame(maxWidth: .infinity).frame(height: 58)
            .background(selected == day ? Color(.secondarySystemFill) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(([day.text("EEEEdMMMM")] + list.map { "\($0.sub.name), \(price($0.sub))" }).joined(separator: ". "))
        .accessibilityAddTraits(selected == day ? .isSelected : [])
    }

    private func move(to d: Day) { month = d; selected = nil }

    // MARK: Lista

    @ViewBuilder private var rows: some View {
        HStack {
            Picker("Mostrar", selection: $scope) {
                Text(selected?.text("dMMMM") ?? (isCurrent ? "Este mes" : first.text("MMMM").capitalized)).tag(Scope.month)
                Text("Todas (\(store.subs.count))").tag(Scope.all)
            }
            .pickerStyle(.segmented).labelsHidden()
            Menu {
                Picker("Ordenar", selection: $order) { ForEach(Order.allCases, id: \.self) { Text($0.rawValue) } }
            } label: { Image(systemName: "arrow.up.arrow.down").frame(width: 44, height: 44) }
                .accessibilityLabel("Ordenar")
        }
        .listRowSeparator(.hidden)

        if scope == .all {
            ForEach(sorted(store.subs.map { ($0, $0.nextCharge(from: today)) }), id: \.0.id) { s, d in row(s, d, all: true) }
        } else {
            let list = monthCharges.filter { selected == nil || $0.day == selected }
            let next = list.filter { $0.day >= today }, past = list.filter { $0.day < today }
            if list.isEmpty {
                Text(selected == nil ? "No hay cobros este mes." : "No hay cobros este día.").foregroundStyle(.secondary)
            }
            chargeRows(next)
            if !past.isEmpty {
                Text("Ya pasaron").font(.headline).padding(.top, 8).listRowSeparator(.hidden)
                chargeRows(past)
            }
        }
    }

    private func chargeRows(_ list: [Charge]) -> some View {
        ForEach(sorted(list.map { ($0.sub, $0.day) }).map { Charge(sub: $0.0, day: $0.1!) }) { row($0.sub, $0.day, all: false) }
    }

    private func sorted(_ v: [(Subscription, Day?)]) -> [(Subscription, Day?)] {
        v.sorted { a, b in
            switch order {
            case .date: (a.1?.n ?? .max, a.0.name) < (b.1?.n ?? .max, b.0.name)
            case .price: a.0.currency == b.0.currency ? a.0.price > b.0.price : a.0.currency < b.0.currency
            case .name: a.0.name.localizedStandardCompare(b.0.name) == .orderedAscending
            }
        }
    }

    private func row(_ s: Subscription, _ day: Day?, all: Bool) -> some View {
        Button { editing = s } label: {
            HStack(spacing: 12) {
                ServiceIcon(name: s.name)
                VStack(alignment: .leading) {
                    Text(s.name).fontWeight(.semibold)
                    Text(when(s, day) + (all ? ". \(s.cycle.label)" : "")).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(price(s)).fontWeight(.bold).monospacedDigit()
            }
            .opacity(day.map { $0 < today } ?? false ? 0.6 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions {
            Button("Eliminar", role: .destructive) { remove(s) }
            Button(s.isPaused ? "Reanudar" : "Pausar") { var c = s; c.isPaused.toggle(); store.save(c) }.tint(.gray)
        }
    }

    private func price(_ s: Subscription) -> String { Money.text(s.price, s.currency, showCode: store.showsCode) }

    private func when(_ s: Subscription, _ day: Day?) -> String {
        guard let day else { return "En pausa" }
        var t = day.text(day.parts.y == today.parts.y ? "EEEdMMM" : "EEEdMMMyyyy")
        switch day - today {
        case 0: t += ", hoy"
        case 1: t += ", mañana"
        case 2...7: t += ", en \(day - today) días"
        default: break
        }
        return s.isTrial && day == s.anchor && day >= today ? "Termina la prueba: \(t)" : t
    }

    // MARK: Inicio y borrado

    private var start: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Añade tu primera suscripción").font(.title2.bold())
            Text("Elige un servicio o escribe el tuyo. Solo necesitas el precio y la fecha de un cobro.").foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), alignment: .leading)], alignment: .leading, spacing: 8) {
                ForEach(Presets.all, id: \.name) { p in
                    Button { editing = blank(p.name) } label: {
                        HStack { ServiceIcon(name: p.name, size: 30); Text(p.name); Spacer(minLength: 0) }.frame(minHeight: 44)
                    }
                }
            }
            Button("Ver un ejemplo") { store.startDemo() }.buttonStyle(.bordered)
        }
        .buttonStyle(.borderless)
        .listRowSeparator(.hidden)
    }

    private func blank(_ name: String = "") -> Subscription {
        Subscription(name: name, price: 0, currency: Money.defaultCurrency, anchor: selected ?? today)
    }

    private func remove(_ s: Subscription) {
        store.delete(s)
        withAnimation { deleted = s }
    }

    @ViewBuilder private var undoBar: some View {
        if let s = deleted {
            HStack {
                Text("\(s.name) eliminada").lineLimit(1)
                Spacer()
                Button("Deshacer") { store.save(s); deleted = nil }.fontWeight(.bold)
            }
            .padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)).padding(.horizontal)
            .task(id: s.id) {
                try? await Task.sleep(for: .seconds(8))
                if !Task.isCancelled { withAnimation { deleted = nil } }
            }
        }
    }
}

#Preview {
    let store = Store(url: .temporaryDirectory.appending(path: "preview.json"))
    store.startDemo()
    return ContentView().environment(store)
}
