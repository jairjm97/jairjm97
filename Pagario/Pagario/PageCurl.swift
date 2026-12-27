import SwiftUI

/// Aplica el shader `pageCurl`. El margen extra deja sitio para que la hoja salga de su marco.
private struct CurlEffect: ViewModifier, Animatable {
    var progress: Double
    let back: Color
    static let side: CGFloat = 24, top: CGFloat = 200

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let g = progress, back = back, side = Self.side, top = Self.top
        content
            .padding(EdgeInsets(top: top, leading: side, bottom: side, trailing: side))
            .background(Color.black.opacity(0.004)) // hace que la capa incluya el margen
            .drawingGroup() // una sola imagen: si no, cada número se enrolla por su cuenta
            .visualEffect { view, proxy in
                view.layerEffect(
                    ShaderLibrary.pageCurl(
                        .float4(side, top, proxy.size.width - 2 * side, proxy.size.height - top - side),
                        .float(g),
                        .color(back)),
                    maxSampleOffset: proxy.size)
            }
            .padding(EdgeInsets(top: -top, leading: -side, bottom: -side, trailing: -side))
    }
}

/// Una hoja que se anima sola al aparecer: hacia delante se va; hacia atrás vuelve.
struct CurlingPage<Page: View>: View {
    let forward: Bool
    let done: () -> Void
    let page: Page
    @State private var progress: Double
    @Environment(\.colorScheme) private var scheme

    init(forward: Bool, done: @escaping () -> Void, @ViewBuilder page: () -> Page) {
        self.forward = forward
        self.done = done
        self.page = page()
        _progress = State(initialValue: forward ? 0 : 1)
    }

    var body: some View {
        page
            .modifier(CurlEffect(progress: progress, back: scheme == .dark ? Color(hex: 0x3D3D3D) : Color(hex: 0xFBFBFB)))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                #if DEBUG
                // "-curl 0.4" deja la hoja quieta a medio camino, para revisarla en una captura.
                let fixed = UserDefaults.standard.double(forKey: "curl")
                if fixed > 0 { progress = fixed; return }
                #endif
                withAnimation(.easeInOut(duration: 0.78)) { progress = forward ? 1 : 0 } completion: { done() }
            }
    }
}
