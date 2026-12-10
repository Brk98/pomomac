# PomoMac 🍅

Pomodoro de barra de menú para macOS, hecho para enfocarte al 100%. Versión **gratuita** (1.0.1).

- **Autor:** Brayan Pablo Puerto Coronado
- **GitHub:** [Brk98/pomomac](https://github.com/Brk98/pomomac)
- **Plataforma:** macOS 14 (Sonoma) o superior · Apple Silicon e Intel
- **Stack:** Swift + SwiftUI + AppKit, sin dependencias externas
- **Licencia:** uso personal

---

## Capturas

<p align="center">
  <img src="docs/screenshots/timer-dark.png" width="260" alt="Timer corriendo con Modo Caminadora activo">
  <img src="docs/screenshots/stats-dark.png" width="260" alt="Estadísticas de la semana">
  <img src="docs/screenshots/settings-dark.png" width="260" alt="Ajustes y atajos">
</p>

<p align="center">
  <img src="docs/screenshots/timer-light.png" width="260" alt="Timer en modo claro">
  <img src="docs/screenshots/stats-light.png" width="260" alt="Estadísticas en modo claro">
</p>

<p align="center"><sub>Timer · Estadísticas · Ajustes — modo oscuro y claro (datos de ejemplo)</sub></p>

## Qué hace

| Función | Detalle |
|---|---|
| ⏱ Timer en la barra de menú | Al iniciar, arriba ves el icono de reloj + el tiempo que falta (`⏱ 24:13`). En reposo solo se ve el icono. |
| Popover de control | Clic en el icono → iniciar/pausar (también con **espacio**), cancelar ✕, saltar ⏭, +1 min. |
| Fases | Enfoque (25), Descanso (5), Descanso largo (15) cada 4 sesiones. Todo configurable. |
| Etiquetas | Trabajo, Código, Estudio, Lectura, Escritura, Personal, Enfoque. |
| **Atajos (Shortcuts)** | Eliges un atajo tuyo que se ejecuta al **iniciar** el enfoque y otro que se ejecuta al **terminar, cancelar o saltar** (o si cierras la app a la mitad). |
| Estadísticas | Semana / Mes / Todo: tiempo enfocado, días con foco, sesiones, promedio, abandonos, gráfica de 7 días y dona por etiqueta. |
| Notificaciones + sonido | Aviso al acabar cada fase. |
| Abrir al iniciar sesión | Opción en Ajustes. |

## Cómo usar tus atajos (Modo Caminadora ↔ Modo normal)

1. Abre PomoMac → en la pantalla del timer verás dos pastillas: **`Trabajo` + `⚡ Sin atajo`**.
2. En la del rayo elige **Modo Caminadora** (salen todos los atajos que tienes en la app Atajos).
3. En **Ajustes → Atajos** confirma que *Al terminar / cancelar* sea **Modo normal** (se elige solo la primera vez si existe un atajo con ese nombre).
4. Dale ▶: se ejecuta *Modo Caminadora* y el rayo se pone relleno (⚡ activo).
5. Cuando el enfoque **termina**, lo **cancelas** ✕ o lo **saltas** ⏭ → se ejecuta *Modo normal* y vuelves a tu estado normal.

> La primera vez macOS puede pedir permiso para que PomoMac ejecute atajos. Si creas un atajo nuevo, usa "Actualizar lista".
> Los descansos no disparan atajos; solo el bloque de enfoque.

## Cómo funciona por dentro ("cómo jala")

```
Sources/PomoMac/
├── main.swift            Arranca la app como "accessory" (sin icono en el Dock)
├── AppDelegate.swift     Crea el NSStatusItem (icono + tiempo) y el NSPopover con la UI
├── PomodoroTimer.swift   Cerebro: fases, estados (idle/running/paused), ajustes, atajos
├── ShortcutsBridge.swift Habla con la app Atajos vía el CLI /usr/bin/shortcuts (list / run)
├── SessionStore.swift    Guarda las sesiones en JSON + notificaciones
├── Views.swift           Pestañas: Timer y Ajustes
├── StatsView.swift       Pestaña de estadísticas (Swift Charts)
└── Screenshotter.swift   Modo --screenshots: dibuja las vistas a PNG para el README
```

- **El tiempo no se desfasa:** al iniciar se calcula una `endDate`; cada 0.25 s se recalcula `endDate - ahora`. Si la Mac se duerme, al despertar el timer está correcto.
- **Barra de menú:** `AppDelegate` escucha los cambios del timer (Combine) y reescribe el título del `NSStatusItem` con fuente monoespaciada para que los números no "bailen".
- **Sesiones:** al acabar un enfoque se guarda `{inicio, fin, segundos, etiqueta, completada}`. Si cancelas después de ≥1 min cuenta como **abandono**. Archivo: `~/Library/Application Support/PomoMac/sessions.json`.
- **Ajustes:** se guardan en `UserDefaults` (dominio `app.pomomac.PomoMac`).
- **Atajos:** `ShortcutsBridge.run("Modo Caminadora")` lanza `shortcuts run "Modo Caminadora"`. El timer marca `shortcutActive = true` y, al terminar/cancelar/saltar, llama `restoreShortcut()` que ejecuta el atajo de fin una sola vez.

## Compilar y generar el .dmg

Requisitos: Xcode (o Command Line Tools) con Swift 5.10+.

```bash
./scripts/build.sh
```

Esto:
1. Compila en release universal (arm64 + x86_64) con SwiftPM.
2. Arma `build/PomoMac.app` (Info.plist + icono generado por `scripts/make_icon.swift`).
3. Firma ad-hoc (`codesign -s -`).
4. Crea `build/PomoMac.dmg` con acceso directo a Aplicaciones.

Para regenerar las capturas del README (usa datos de ejemplo, no toca tus sesiones ni ejecuta atajos):

```bash
./scripts/build.sh && build/PomoMac.app/Contents/MacOS/PomoMac --screenshots docs/screenshots
```

Para desarrollo rápido:

```bash
swift build && .build/debug/PomoMac
```

## Instalar

**[⬇️ Descargar la última versión (.dmg)](https://github.com/Brk98/pomomac/releases/latest)**

1. Abre el `.dmg` (o `build/PomoMac.dmg` si lo compilaste tú) y arrastra **PomoMac** a **Aplicaciones**.
2. La primera vez: clic derecho → **Abrir** (la app no está notarizada por Apple, por eso macOS pregunta).
3. Acepta las notificaciones.

## Versionado

- Versión en `Resources/Info.plist` → `CFBundleShortVersionString`.
- El historial de cambios vive en git (`git log`).

## Ideas para una versión Pro

Sincronizar con iCloud, metas diarias, bloqueo de sitios/apps, atajo distinto por etiqueta, exportar CSV.
