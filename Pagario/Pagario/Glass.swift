import SwiftUI

// Liquid Glass en iOS 26 o posterior; material translúcido en iOS 17 y 18.
// Va solo en los controles que flotan: el calendario y la lista son contenido y quedan debajo.

extension View {
    @ViewBuilder func glass<S: Shape>(in shape: S) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: shape)
        } else {
            materialGlass(in: shape)
        }
        #else
        materialGlass(in: shape)
        #endif
    }

    private func materialGlass<S: Shape>(in shape: S) -> some View {
        background(.ultraThinMaterial, in: shape)
            .overlay { shape.stroke(Color.primary.opacity(0.1), lineWidth: 0.5) }
            .shadow(color: .black.opacity(0.1), radius: 10, y: 4)
    }

    @ViewBuilder func glassButton() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered)
        }
        #else
        buttonStyle(.bordered)
        #endif
    }
}

/// Agrupa piezas de cristal cercanas para que se fundan entre sí.
struct GlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// "Hoy" y las flechas de mes, flotando sobre la hoja.
struct MonthControls: View {
    let showsToday: Bool
    let onMove: (Int) -> Void
    let onToday: () -> Void

    var body: some View {
        GlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                if showsToday {
                    Button("Hoy", action: onToday)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 6)
                        .glass(in: Capsule())
                }
                HStack(spacing: 0) {
                    Button { onMove(-1) } label: { Image(systemName: "chevron.left") }.accessibilityLabel("Mes anterior")
                    Button { onMove(1) } label: { Image(systemName: "chevron.right") }.accessibilityLabel("Mes siguiente")
                }
                .font(.body.weight(.semibold))
                .glass(in: Capsule())
            }
            .buttonStyle(CircleButtonStyle())
        }
    }
}

/// Los mismos controles dibujados en el papel: la hoja que gira es una imagen y no puede llevar cristal.
struct PrintedMonthControls: View {
    let showsToday: Bool

    var body: some View {
        HStack(spacing: 8) {
            if showsToday {
                Text("Hoy").font(.subheadline.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44).padding(.horizontal, 6)
                    .background(Color.primary.opacity(0.04), in: Capsule())
            }
            HStack(spacing: 0) {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }
            .font(.body.weight(.semibold))
            .background(Color.primary.opacity(0.04), in: Capsule())
        }
    }
}

/// Barra flotante inferior: qué lista se ve y en qué orden.
struct ListBar: View {
    @Binding var scope: ContentView.Scope
    @Binding var order: ContentView.Order
    let monthTitle: String
    let count: Int
    @Namespace private var pill

    var body: some View {
        GlassGroup(spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 0) {
                    segment(monthTitle, .month)
                    segment("Todas (\(count))", .all)
                }
                .padding(4)
                .glass(in: Capsule())
                Menu {
                    Picker("Ordenar", selection: $order) {
                        ForEach(ContentView.Order.allCases, id: \.self) { Text($0.rawValue) }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down").font(.body.weight(.semibold))
                        .frame(width: 52, height: 52).contentShape(Circle())
                }
                .glass(in: Circle())
                .accessibilityLabel("Ordenar")
            }
        }
        .padding(.horizontal, 20).padding(.bottom, 4)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func segment(_ title: String, _ value: ContentView.Scope) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.3)) { scope = value }
        } label: {
            Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background {
                    if scope == value {
                        Capsule().fill(Color.primary.opacity(0.1)).matchedGeometryEffect(id: "pill", in: pill)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(scope == value ? .isSelected : [])
    }
}
