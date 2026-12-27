import SwiftUI

extension Color {
    static let paper = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.12, alpha: 1) : .white })
}

/// Una hoja del calendario: un mes completo.
struct CalendarPage: View {
    let month: Day
    let today: Day
    let charges: [Charge]
    let selected: Day?
    /// Cuántas veces ha saltado el icono de cada día.
    let pops: [Day: Int]
    let cellHeight: CGFloat
    let price: (Subscription) -> String
    let onSelect: (Day) -> Void
    let onMove: (Int) -> Void
    let onToday: () -> Void

    private var first: Day { let p = month.parts; return Day(p.y, p.m, 1) }
    private var last: Day { let p = month.parts; return Day(p.y, p.m + 1, 0) }

    var body: some View {
        let byDay = Dictionary(grouping: charges, by: \.day)
        let offset = (Day.utc.component(.weekday, from: first.utcDate) + 5) % 7
        VStack(spacing: 4) {
            title
            HStack(spacing: 0) {
                ForEach(["Lu", "Ma", "Mi", "Ju", "Vi", "Sá", "Do"], id: \.self) { d in
                    Text(d).font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            VStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { week in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { i in
                            let day = first + (week * 7 + i - offset)
                            cell(day, byDay[day] ?? [])
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 10).padding(.top, 14).padding(.bottom, 8)
        .background(Color.paper, in: RoundedRectangle(cornerRadius: 18))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var title: some View {
        HStack(spacing: 0) {
            Text(first.text("MMMM").capitalized).fontWeight(.heavy)
            Text(" " + String(first.parts.y)).fontWeight(.medium).foregroundStyle(.secondary)
            Spacer()
            if !(first <= today && today <= last) {
                Button("Hoy", action: onToday).font(.body.weight(.medium)).padding(.horizontal, 8).frame(minHeight: 44)
            }
            Button { onMove(-1) } label: { Image(systemName: "chevron.left") }.accessibilityLabel("Mes anterior")
            Button { onMove(1) } label: { Image(systemName: "chevron.right") }.accessibilityLabel("Mes siguiente")
        }
        .font(.title3)
        .padding(.leading, 8)
        .buttonStyle(CircleButtonStyle())
    }

    @ViewBuilder private func cell(_ day: Day, _ list: [Charge]) -> some View {
        if day < first || day > last {
            Text("\(day.parts.d)").font(.system(size: 16)).foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity).frame(height: cellHeight)
                .accessibilityHidden(true)
        } else {
            Button { onSelect(day) } label: {
                Group {
                    if list.isEmpty { number(day) } else { tile(day, list) }
                }
                .frame(maxWidth: .infinity).frame(height: cellHeight)
                .background(selected == day ? Color(uiColor: .secondarySystemFill) : .clear, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(([day.text("EEEEdMMMM")] + list.map { "\($0.sub.name), \(price($0.sub))" }).joined(separator: ". "))
            .accessibilityAddTraits(selected == day ? .isSelected : [])
        }
    }

    private func number(_ day: Day) -> some View {
        Text("\(day.parts.d)")
            .font(.system(size: 16, weight: .semibold)).monospacedDigit()
            .foregroundStyle(day == today ? Color(uiColor: .systemBackground) : Color.primary)
            .frame(width: 28, height: 28)
            .background(day == today ? Color.primary : Color.clear, in: Circle())
    }

    /// Iconos algo torcidos, como pegatinas, con el día en la esquina.
    private func tile(_ day: Day, _ list: [Charge]) -> some View {
        let size = min(cellHeight - 6, 32)
        let tilt = [-5.0, 4, -3, 6][abs(day.n) % 4]
        return ZStack {
            if list.count > 1 {
                ServiceIcon(name: list[1].sub.name, size: size).rotationEffect(.degrees(tilt + 9)).offset(x: 6, y: -4)
            }
            ServiceIcon(name: list[0].sub.name, size: size).rotationEffect(.degrees(tilt))
        }
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 1) {
                if day < today { Image(systemName: "checkmark").font(.system(size: 7, weight: .heavy)).foregroundStyle(.green) }
                Text("\(day.parts.d)").font(.system(size: 11, weight: .bold)).foregroundStyle(day == today ? Color.paper : Color.primary)
            }
            .fixedSize() // el día nunca se recorta
            .padding(.horizontal, 3).padding(.vertical, 1)
            .background(day == today ? Color.primary : Color.paper, in: RoundedRectangle(cornerRadius: 5))
            .shadow(color: .black.opacity(0.2), radius: 1, y: 1)
            .offset(x: 11, y: 6)
        }
        .keyframeAnimator(initialValue: 1.0, trigger: pops[day] ?? 0) { view, scale in
            view.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(1.28, duration: 0.16)
                SpringKeyframe(1.0, duration: 0.4, spring: .bouncy)
            }
        }
    }
}

struct CircleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: 44, minHeight: 44)
            .background(Capsule().fill(Color.primary.opacity(configuration.isPressed ? 0.12 : 0)).padding(4))
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.2), value: configuration.isPressed)
    }
}

struct Rings: View {
    var body: some View {
        HStack {
            ForEach(0..<11, id: \.self) { i in
                if i > 0 { Spacer(minLength: 0) }
                Capsule()
                    .fill(LinearGradient(colors: [Color(white: 0.45), Color(white: 0.96), Color(white: 0.5)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: 7, height: 22)
                    .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
            }
        }
        .padding(.horizontal, 26)
        .offset(y: -11)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
