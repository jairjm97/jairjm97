# Pagario

App de iPhone (SwiftUI, iOS 17 o posterior) para ver tus suscripciones en un calendario y saber cuánto falta por pagar este mes.

## Abrirla

1. Abre `Pagario/Pagario.xcodeproj` con Xcode 16 o posterior.
2. Elige un simulador de iPhone y pulsa ⌘R.
3. Para tu iPhone: en *Signing & Capabilities* del target Pagario elige tu equipo. Si el identificador ya está en uso, cámbialo.

Los datos se guardan solo en el dispositivo. No hay servidor ni conversión entre monedas: cada moneda se suma aparte.

### Si no compila

- *Cannot execute tool 'metal' due to missing Metal Toolchain*: Xcode 26 descarga las herramientas de Metal aparte. Ve a *Settings > Components* y descarga *Metal Toolchain*, o ejecuta `xcodebuild -downloadComponent MetalToolchain`.
- *Signing for "Pagario" requires a development team*: elige tu equipo en *Signing & Capabilities*, o usa un simulador.

## Código

- `Models.swift`: días, ciclos de cobro y dinero.
- `Store.swift`: lectura y guardado en JSON.
- `Reminders.swift`: avisos locales. iOS admite 64 pendientes, así que se programan los 60 más cercanos y se renuevan al abrir la app.
- `ContentView.swift`, `CalendarPage.swift` y `EditView.swift`: pantallas.
- `Glass.swift`: controles de Liquid Glass (iOS 26 y Xcode 26); en versiones anteriores usan un material translúcido.
- `PageCurl.metal` y `PageCurl.swift`: la hoja que se enrolla al cambiar de mes. Con *Reducir movimiento* activado no se anima.
