# Al día

App de iPhone (SwiftUI, iOS 17 o posterior) para ver tus suscripciones en un calendario y saber cuánto falta por pagar este mes.

## Abrirla

1. Abre `AlDia/AlDia.xcodeproj` con Xcode 16 o posterior.
2. Elige un simulador de iPhone y pulsa ⌘R.
3. Para tu iPhone: en *Signing & Capabilities* del target AlDia elige tu equipo. Si el identificador ya está en uso, cámbialo.

Los datos se guardan solo en el dispositivo. No hay servidor ni conversión entre monedas: cada moneda se suma aparte.

## Código

- `Models.swift`: días, ciclos de cobro y dinero.
- `Store.swift`: lectura y guardado en JSON.
- `Reminders.swift`: avisos locales. iOS admite 64 pendientes, así que se programan los 60 más cercanos y se renuevan al abrir la app.
- `ContentView.swift`, `CalendarPage.swift` y `EditView.swift`: pantallas.
- `PageCurl.metal` y `PageCurl.swift`: la hoja que se enrolla al cambiar de mes. Con *Reducir movimiento* activado no se anima.
