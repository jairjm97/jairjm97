import SwiftUI

struct EditView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var sub: Subscription
    let isNew: Bool
    let onDelete: (Subscription) -> Void
    @State private var priceText: String

    init(sub: Subscription, isNew: Bool, onDelete: @escaping (Subscription) -> Void) {
        _sub = State(initialValue: sub)
        self.isNew = isNew
        self.onDelete = onDelete
        _priceText = State(initialValue: isNew ? "" : sub.price.formatted(.number.grouping(.never).precision(.fractionLength(0...2))))
    }

    private var price: Decimal? { Money.parse(priceText) }
    private var name: String { sub.name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var date: Binding<Date> {
        Binding(get: { sub.anchor.localDate }, set: { sub.anchor = Day(local: $0) })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Servicio", text: $sub.name).accessibilityIdentifier("name")
                    HStack {
                        TextField("Precio", text: $priceText).keyboardType(.decimalPad).accessibilityIdentifier("price")
                        Picker("Moneda", selection: $sub.currency) {
                            ForEach(Money.currencies, id: \.self) { Text($0) }
                        }
                        .labelsHidden()
                    }
                }
                Section {
                    Picker("Se cobra", selection: $sub.cycle) { ForEach(Cycle.allCases) { Text($0.label) } }
                    DatePicker("Fecha de cobro", selection: date, displayedComponents: .date)
                    Toggle("Prueba gratis hasta esa fecha", isOn: $sub.isTrial)
                } footer: {
                    Text("Pon el próximo cobro, o uno anterior si quieres verlo en meses pasados.")
                }
                Section {
                    Picker("Recordatorio", selection: $sub.remindBefore) {
                        Text("El mismo día").tag(Int?.some(0))
                        Text("1 día antes").tag(Int?.some(1))
                        Text("3 días antes").tag(Int?.some(3))
                        Text("7 días antes").tag(Int?.some(7))
                        Text("Sin aviso").tag(Int?.none)
                    }
                    Toggle("En pausa", isOn: $sub.isPaused)
                } footer: {
                    Text("Los avisos llegan a las 9:00. Necesitan que permitas las notificaciones.")
                }
                if !isNew {
                    Button("Eliminar suscripción", role: .destructive) { onDelete(sub); dismiss() }
                }
            }
            .navigationTitle(isNew ? "Nueva suscripción" : "Editar suscripción")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar", action: save).disabled(name.isEmpty || price == nil)
                }
            }
        }
    }

    private func save() {
        guard let price else { return }
        var s = sub
        s.name = name
        s.price = price
        UserDefaults.standard.set(s.currency, forKey: "currency")
        store.save(s)
        dismiss()
    }
}
