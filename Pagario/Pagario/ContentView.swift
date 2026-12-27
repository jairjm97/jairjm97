import SwiftUI

struct ContentView: View {
    enum Scope: Hashable { case month, all }
    enum Order: String, CaseIterable { case date = "Por fecha", price = "Por precio", name = "Por nombre" }

    /// La hoja que está pasando y la que queda debajo.
    struct Flip: Identifiable { let id = UUID(); let page: Day; let under: Day; let forward: Bool }
    struct ListKey: Hashable { let month: Day; let selected: Day?; let scope: Scope }

    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var today = Day.today
    @State private var month = Day.today.monthStart
    /// Mes del resumen: cambia cuando la hoja termina de pasar.
    @State private var totalsMonth = Day.today.monthStart
    @State private var flip: Flip?
    @State private var pops: [Day: Int] = [:]
    @State private var listHeight: CGFloat = 0
    @State private var scrolled = false
    @State private var selected: Day?
    @State private var scope = Scope.month
    @State private var order = Order.date
    @State private var editing: Subscription?
    @State private var deleted: Subscription?

    private var isCurrent: Bool { month == today.monthStart }
    private func charges(in m: Day) -> [Charge] { store.charges(from: m, to: m.monthEnd) }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                VStack(spacing: 0) {
                    summary
                    if store.isDemo { demoBanner }
                    calendar(cell: geo.size.height < 620 ? 29 : 37)
                        .zIndex(1) // la hoja pasa por encima de la cabecera
                    if store.subs.isEmpty {
                        ScrollView { start.padding(16) }
                    } else {
                        rows
                    }
                }
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("Pagario")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Añadir", systemImage: "plus") { editing = blank() }
                }
            }
        }
        .tint(Color.primary)
        #if DEBUG
        .task { // para grabar la animación desde la línea de comandos
            if ProcessInfo.processInfo.arguments.contains("-edit") { editing = blank("Netflix") }
            guard ProcessInfo.processInfo.arguments.contains("-flip") else { return }
            for step in [1, -1] {
                try? await Task.sleep(for: .seconds(4))
                move(to: month.adding(months: step))
            }
        }
        #endif
        .sensoryFeedback(.impact(weight: .light), trigger: month)
        .sheet(item: $editing) { s in
            EditView(sub: s, isNew: !store.subs.contains { $0.id == s.id }, onDelete: remove)
        }
        .safeAreaInset(edge: .bottom) { undoBar }
        .alert("Pagario", isPresented: Binding(get: { store.errorText != nil }, set: { if !$0 { store.errorText = nil } })) {
            Button("Entendido") {}
        } message: { Text(store.errorText ?? "") }
        .onChange(of: phase, initial: true) {
            guard phase == .active else { return }
            if today != .today {
                today = .today
                flip = nil; selected = nil
                month = today.monthStart; totalsMonth = month
            }
            if !store.subs.isEmpty { store.syncReminders() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            today = .today
        }
    }

    // MARK: Resumen

    private var summary: some View {
        let m = totalsMonth, current = m == today.monthStart
        let list = charges(in: m)
        let due = current ? list.filter { $0.day >= today } : list
        let name = m.text("MMMM")
        let dueT = totals(due.map { ($0.sub.price, $0.sub.currency) })
        let monthT = totals(list.map { ($0.sub.price, $0.sub.currency) })
        let yearT = totals(store.subs.filter { !$0.isPaused }.map { ($0.cycle.perYear($0.price), $0.currency) })
        return VStack(alignment: .leading, spacing: 0) {
            Text(current ? "Por pagar en \(name)" : m < today ? "Cobrado en \(name)" : "Se cobrará en \(name)")
                .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                .contentTransition(.opacity)
            Text(dueT[0])
                .font(.system(size: 50, weight: .heavy))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
                .frame(height: 56, alignment: .leading)
                .contentTransition(reduceMotion ? .opacity : .numericText()) // ruedan solo los dígitos que cambian
                .accessibilityIdentifier("total")
            ForEach(dueT.dropFirst(), id: \.self) { Text("+ \($0)").font(.headline) }
            HStack(alignment: .top, spacing: 28) {
                fact("Total de \(name)", monthT)
                fact("Al año", yearT)
            }
            .padding(.top, 6)
        }
        .animation(.snappy(duration: 0.5), value: dueT + [name])
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.bottom, 8)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func fact(_ title: String, _ values: [String]) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            ForEach(values, id: \.self) { Text($0).font(.headline).monospacedDigit() }
        }
        .accessibilityElement(children: .combine)
    }

    private func totals(_ v: [(Decimal, String)]) -> [String] {
        Money.totals(v, main: store.mainCurrency).map { Money.text($0.sum, $0.code, showCode: store.showsCode) }
    }

    private var demoBanner: some View {
        HStack(spacing: 12) {
            Text("Ejemplo con precios inventados. No se guarda.").font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Usar las mías") { deleted = nil; selected = nil; store.endDemo() }
                .font(.subheadline.weight(.medium)).glassButton().fixedSize()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
    }

    // MARK: Calendario

    private func calendar(cell: CGFloat) -> some View {
        page(flip?.under ?? month, cell)
            .background { // las hojas que quedan debajo
                ForEach([8.0, 4.0], id: \.self) { y in
                    RoundedRectangle(cornerRadius: 18).fill(Color.paper)
                        .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                        .padding(.horizontal, y / 2).offset(y: y)
                }
            }
            .compositingGroup() // una sola sombra para toda la hoja, no una por número
            .shadow(color: .black.opacity(0.12), radius: 14, y: 8)
            .overlay(alignment: .top) { Rings() }
            .overlay(alignment: .topTrailing) {
                MonthControls(showsToday: (flip?.under ?? month) != today.monthStart,
                              onMove: { move(to: month.adding(months: $0)) },
                              onToday: { move(to: today) })
                    .padding(.top, 14).padding(.trailing, 10)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            .overlay {
                if let f = flip {
                    CurlingPage(forward: f.forward) { finish(f) } page: { page(f.page, cell, prints: true) }
                        .id(f.id)
                }
            }
            .gesture(DragGesture(minimumDistance: 30).onEnded { g in
                let dx = g.translation.width, dy = g.translation.height
                let d = abs(dy) > abs(dx) ? dy : dx
                move(to: month.adding(months: d < 0 ? 1 : -1))
            })
            .padding(.horizontal, 16).padding(.top, 24).padding(.bottom, 18)
    }

    private func page(_ m: Day, _ cell: CGFloat, prints: Bool = false) -> CalendarPage {
        CalendarPage(month: m, today: today, charges: charges(in: m), selected: selected, pops: pops, cellHeight: cell,
                     price: price, printsControls: prints, onSelect: select)
    }

    private func select(_ day: Day) {
        withAnimation(.snappy) { selected = selected == day ? nil : day; scope = .month }
        pops[day, default: 0] += 1
    }

    private func move(to d: Day) {
        let new = d.monthStart, old = month
        guard new != old else { return }
        selected = nil
        month = new
        if reduceMotion {
            totalsMonth = new
        } else {
            let forward = new > old
            flip = Flip(page: forward ? old : new, under: forward ? new : old, forward: forward)
        }
    }

    private func finish(_ f: Flip) {
        guard flip?.id == f.id else { return } // ya empezó a pasar otra hoja
        flip = nil
        totalsMonth = month
    }

    // MARK: Lista

    private var rows: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) { rowList }
                .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 12)
                .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).minY < -1 } action: { scrolled = $0 }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
        .id(ListKey(month: month, selected: selected, scope: scope))
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 10)
                Color.black.ignoresSafeArea(edges: .bottom)
            }
        }
        // La lista sigue por debajo de la barra, y el cristal deja verla.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ListBar(scope: $scope, order: $order,
                    monthTitle: selected?.text("dMMMM") ?? (isCurrent ? "Este mes" : month.text("MMMM").capitalized),
                    count: store.subs.count)
        }
    }

    @ViewBuilder private var rowList: some View {
        if scope == .all {
            ForEach(sorted(store.subs.map { ($0, $0.nextCharge(from: today)) }), id: \.0.id) { s, d in row(s, d, all: true) }
        } else {
            let list = charges(in: month).filter { selected == nil || $0.day == selected }
            let past = list.filter { $0.day < today }
            if list.isEmpty {
                Text(selected == nil ? "No hay cobros este mes." : "No hay cobros este día.")
                    .foregroundStyle(.secondary).padding(.vertical, 12)
            }
            chargeRows(list.filter { $0.day >= today })
            if !past.isEmpty {
                Text("Ya pasaron").font(.headline).padding(.top, 14).padding(.bottom, 4)
                chargeRows(past)
            }
        }
    }

    private func chargeRows(_ list: [Charge]) -> some View {
        let ordered = sorted(list.map { ($0.sub, $0.day) }).map { Charge(sub: $0.0, day: $0.1!) }
        return ForEach(ordered) { c in
            row(c.sub, c.day, all: false)
                // El icono del calendario salta cuando su fila entra en la lista.
                .onGeometryChange(for: Bool.self) { [listHeight] g in
                    let f = g.frame(in: .scrollView)
                    return f.midY > 0 && f.midY < listHeight - 16
                } action: { visible in
                    if visible && scrolled { pops[c.day, default: 0] += 1 }
                }
        }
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
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Editar", systemImage: "pencil") { editing = s }
            Button(s.isPaused ? "Reanudar" : "Pausar", systemImage: s.isPaused ? "play" : "pause") { var c = s; c.isPaused.toggle(); store.save(c) }
            Button("Eliminar", systemImage: "trash", role: .destructive) { remove(s) }
        }
        .scrollTransition(topLeading: .interactive, bottomTrailing: .identity) { [reduceMotion] view, phase in
            view.blur(radius: phase.isIdentity || reduceMotion ? 0 : 6)
                .opacity(phase.isIdentity ? 1 : 0.1)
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
            Button("Ver un ejemplo") { store.startDemo() }.glassButton()
        }
        .buttonStyle(.borderless)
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
            .padding(.horizontal, 20).frame(minHeight: 52)
            .glass(in: Capsule())
            .padding(.horizontal, 20).padding(.bottom, 6)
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
