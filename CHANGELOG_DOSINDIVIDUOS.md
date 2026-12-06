# Historial de Versiones — Mixxx Android (`by Dosindividuos`)

## Convención de Versionado
- Formato: **`MAJOR.MINOR.PATCH-m<upstream>`** (ej. `1.8.1-m1.9`)
  - **`MAJOR`** (`+1.0.0`): Se dará el salto a **`2.0.0-m2.0`** cuando **`JaviLabarumDJ/mixxx-android` lance `v2.0.0-android`** (mientras tanto se puede avanzar libremente en `1.9.x`, `1.10.x`, `1.11.x`, etc.).
  - **`MINOR`** (`+0.1.0`): Nueva función, cambio de interfaz, soporte para nuevo dispositivo o fusión de actualización `upstream`.
  - **`PATCH`** (`+0.0.1`): Corrección de errores o ajustes puntuales.
  - **`-m<upstream>`**: Versión base de `JaviLabarumDJ/mixxx-android` integrada (ej. `-m1.9` = `v1.9.0-android`).
- **`android:versionCode`**: Se incrementa `+1` en cada APK compilado para permitir actualizar en Android sin desinstalar.

---

## Historial

### `2.0.0-beta.5-m1.9` (`versionCode 37`)
- **Mapeo Libre Universal & Liberación del Launchpad (`MappingMatcher` + `QmlControllerLearningProxy` + `Controller.qml`)**:
  - **Sin secuestro automático del Launchpad**: Mixxx ya no asigna automáticamente los scripts de Groove Station / Programmer Mode (`SysEx 0x0E 0x01`) al conectar un Launchpad, dejándolo libre para que el usuario lo mapee a su gusto (respetando los mapeos guardados por el usuario).
  - **MIDI Learn para cualquier dispositivo**: `QmlControllerLearningProxy` ahora lista y abre automáticamente cualquier controlador MIDI detectado (incluso sin mapeo previo), con botón directo **`🎛 MIDI Learn`** en Ajustes → Controladores.

### `2.0.0-beta.4-m1.9` (`versionCode 36`)
- **Control de Motores DMX en STOP (`QmlDmxProxy` + `DmxLightRack.qml`)**:
  - Los motores Pan/Tilt ahora se detienen automáticamente y vuelven a reposo centrado (`Pan = 128`, `Tilt1 = 64`, `Tilt2 = 64`) cuando ambos decks están en STOP/PAUSA (o en Blackout / Show Master OFF), aplicando Fade-Out configurable (`0s/5s/10s/15s/30s`) según `fade_close_duration`.
  - Botón directo **`⏹ PARAR MOTORES`** / **`▶ MOTOR`** en la barra superior de `DmxLightRack.qml` para detener o reanudar los motores al instante.
  - Curva de velocidad Pan/Tilt suavizada para movimientos más controlados en pistas reales.

### `2.0.0-beta.3-m1.9` (`versionCode 35`)
- **Notificaciones de Actualización In-App (`Mixxx.AppUpdate`)**: Conectado [`qmlappupdateproxy.cpp`](src/qml/qmlappupdateproxy.cpp) al manifiesto oficial (`proyectodosindividuos/mixxx-android-bridge/main/update_manifest.json`) comparando por `versionCode` entero para mostrar el banner y diálogo de descarga/instalación directamente dentro de Mixxx Android.

### `2.0.0-beta.2-m1.9` (`versionCode 34`)
- **Branding Icono Android**: Restaurado el icono anterior de la app (fondo negro con isotipo blanco) manteniendo el nuevo splash y toda la suite DMX/VJ de `2.0.0-beta.1`.

### `2.0.0-beta.1-m1.9` (`versionCode 33`)
- **Submódulo `mixxx-android-bridge` (`8f9a561`, 127 archivos)**: Sincronizado con especificaciones oficiales (`lighting_rack_spec.json`, `dmx_engine_logic.json`, `theme_palette.json`, `branding/`, `vj_stage_spec.md`).
- **Panel DMX de 6 Módulos (`DmxLightRack.qml` + `QmlDmxProxy` a `25 Hz`)**: `1. EQ COLOR`, `2. DIMMER`, `3. BEAT SYNC`, `4. TRANSPORT` (13 presets Boomerang/Robot/Giro/Fijo), `5. FX LIGHT`, `6. ESCENAS` (Capturar, Renombrar, + Nueva, Fade Close), paleta **Serato Pro Dark**, `SHOW MASTER` (`#00FF88` / `#FF3D57`), Platino inmutable (`CH 11 = 152`, `RGBW = 0`) y **LIFO HotCue Coalescing**.
- **Transporte Dual**: WebSocket Wi-Fi PC (`ws://<PC_IP>:9999/qlcplusWS` con `sync_state` bidireccional) + USB-OTG uDMX asíncrono (`0x16C0:0x05DC`).
- **Branding & Modo VJ**: Icono oficial transparente `#9BFF00` (`dosindividuos_icon.svg`), splash oficial `dosindividuos_mixxx_splash.svg` y nuevo **Modo Escénico VJ** (`VjStageView.qml`) limpio 16:9 / 9:16.

### `1.14.1-m1.9` (`versionCode 32`)
- **Fix Selector de Columnas en Vivo**: Propagado `hidden` y `hiddenChanged` en `QmlLibraryTrackListModel` (`qmllibrarytracklistmodel.cpp`) + relayout automático en `TrackList.qml` para que activar/desactivar columnas funcione al instante.
- **27 Columnas Serato/Mixxx**: Añadidas `Etiqueta (Color)`, `Sello / Agrupación (Label)`, `Sample Rate`, `Canales`, `ReplayGain`, `BPM Bloqueado` y `Reproducida`, además de corregir el fondo oscuro del popup `⚙️ Columnas`.
- **Fix Alcance `🌐 Toda la biblioteca`**: Al activar el botón en el buscador, salta automáticamente a `Pistas` (toda la colección) y aplica el filtro.

### `1.14.0-m1.9` (`versionCode 31`)
- **Sin Deezer**: Ocultado Deezer en **Cargar pista** (`QuickLoadDrawer.qml`) y en la barra de la **Biblioteca** ([`+android/Library.qml`](res/qml/+android/Library.qml)).
- **Panel Lateral Adaptado a Teléfonos ([`Browser.qml`](res/qml/Library/+android/Browser.qml))**: Botón `+` de expansión **siempre visible** en pantallas táctiles (sin depender de hover de ratón), tope de desplazamiento horizontal en submenús (`Math.min(depth, 3) * 8`) y texto con ajuste de línea (`Text.Wrap`) para leer completos los nombres de Crates, Subcrates, Equipo, Dispositivos y rutas.

### `1.13.2-m1.9` (`versionCode 30`)
- **Fix Congelamiento de UI (`UdmxHelper.java`)**: Movido el envío USB `controlTransfer` a un hilo dedicado en segundo plano (`uDMX-Worker`) con buffer de último frame, eliminando bloqueos de interfaz mientras suena el audio.
- **Fix Debounce en Buscador y Timers**: Añadido debounce de `180 ms` en el buscador de [`+android/Library.qml`](res/qml/+android/Library.qml) y detenido `m_flipTimer` cuando no hay ningún Serato Flip activo.

### `1.13.1-m1.9` (`versionCode 29`)
- **Fix uDMX USB (`UdmxHelper.java`)**: Corregido el envío por `controlTransfer` para usar bloques de **64 bytes** (en lugar de 512 bytes de golpe que muchos firmwares ATmega8/V-USB descartan), timeout de `200 ms` y respaldo automático por canal (`CMD_SET_SINGLE_CHANNEL 0x01`).
- **Botón `TEST FULL`** en [`DmxLightRack.qml`](res/qml/DmxLightRack.qml) para abrir al instante Dimmer (`CH 6 = 255`) + RGBW (`CH 7–10 = 255`) + Pan/Tilt centrado (`128`).

### `1.13.0-m1.9` (`versionCode 28`)
- **Columnas Configurables (`⚙️ Columnas`)**: Selector en [`+android/Library.qml`](res/qml/+android/Library.qml) para mostrar u ocultar cualquiera de las 21 columnas de Mixxx/Serato (Portada, Título, Artista, BPM, Tonalidad, Duración, Género, Calificación `★`, Álbum, Año, Comentario, Agrupación, N° Pista, Artista del álbum, Compositor, Reproducciones, Última vez, Añadida, Tipo, Bitrate, Ubicación) con scroll horizontal automático.
- **Alcance del Buscador**: Botón en la barra de búsqueda para alternar entre **`📍 En esta lista`** y **`🌐 Toda la biblioteca`**.
- **Búsqueda Tokenizada**: Soporte para buscar fragmentos de palabras en cualquier orden (ej. `daddy gasoli` → `Gasolina - Daddy Yankee`) en Biblioteca, Serato Crates y Extractor Dual-Deck.
- **Nombre de APK Versionado**: Compilación firmada como `mixxx-android-v1.13.0-m1.9-signed.apk`.

### `1.12.0-m1.9` (`versionCode 27`)
- **Biblioteca Simplificada**: Ocultados **Rekordbox** y **Engine DJ** del panel lateral y de Ajustes para dejar solo tus carpetas, Playlists, Crates y Serato.
- **Botón Directo `📁 + Carpeta`**: Nuevo botón en la barra de la biblioteca (`QuickLoadDrawer` y vista completa [`Library.qml`](res/qml/+android/Library.qml)) con accesos de 1 toque a `Music`, `Downloads`, `Mixxx`, tarjeta SD/USB y explorador de carpetas para añadir música y reescanear al instante.

### `1.11.0-m1.9` (`versionCode 26`)
- **Biblioteca (`Reescanear y Limpiar`)**: Nuevo botón **🔄 Reescanear y Limpiar** en la barra de la biblioteca (`QuickLoadDrawer` y vista completa [`Library.qml`](res/qml/+android/Library.qml)) que purga de `mixxxdb.sqlite` todos los enlaces rotos cuyos archivos ya no existen en el almacenamiento (`purgeMissingTracksAndRescan()`), muestra cuántas pistas rotas se eliminaron y lanza un reescaneo completo.

### `1.10.0-m1.9` (`versionCode 25`)
- **Dual-Deck Extractor Wi-Fi (`HTTP :9981` + `WS :9980`)**: Los teléfonos **Esclavos** ahora pueden explorar **toda la biblioteca de Mixxx, Playlists y Crates de Serato** del teléfono Maestro en la pestaña **📚 Música del Maestro** y **extraer (descargar)** las canciones por Wi-Fi a `/storage/emulated/0/Mixxx/DualDeckCache/` para cargarlas directamente en su propio Deck local (`D1` / `D2`), con caché instantánea si el archivo ya existe.

### `1.9.0-m1.9` (`versionCode 24`)
- **Submódulo `mixxx-android-bridge`**: Integrado en `external/mixxx-android-bridge` (`proyectodosindividuos/mixxx-android-bridge`).
- **Mapeos MIDI**: Añadidos presets `Reloop RP-8000 MK2`, `Numark Scratch`, `Launchpad Mini MK3` y `Mixxx-To-Luces-Bridge`, preservando `Reloop Ready` con 38 LEDs RGB y pads vacíos apagados.
- **Motor DMX 17CH (Solo Maestro)**: Regla inmutable Platino (`CH 11 = 152`, `RGBW CH 7–10 = 0`), motor Pan/Tilt 15 Hz, Auto-EQ Tricolor, carga de `custom_scenes.json` y aislamiento estricto en dispositivos Esclavos (`slaveMode`).
- **Serato Crates, Flip & DriveSync**: Lector nativo de `.crate`/`.scrate`, `android_crates_bundle.json`, `.m3u8` y `serato_flips_data.json` en vista `CRATES` (`Mixxx.SeratoSync`).
- **Dual-Deck Network (1–4 Esclavos)**: Servidor/Cliente WebSocket RFC 6455 en puerto `9980` (`Mixxx.DualDeck` + `DualDeckView.qml`) con pantalla Kiosk de Deck 1–4 y bloqueo de controles DMX en esclavos.

### `1.8.2-m1.9` (`versionCode 23`)
- **Fix**: Corregido `vundefined` en pantalla de carga usando `Mixxx.MobileApp.packageVersion` en [`main.qml`](res/qml/+android/main.qml).

### `1.8.1-m1.9` (`versionCode 22`)
- **Fix**: Pads de Hot Cue vacíos en [`Reloop-Ready-scripts.js`](res/controllers/Reloop-Ready-scripts.js) ahora quedan completamente apagados (`[0, 0, 0]`) en lugar de brillo tenue; los pads activos reflejan `hotcue_N_color`.
- **Versioning**: Adopción de versionado híbrido `1.8.1-m1.9` visible en pantalla de carga (`by Dosindividuos • v1.8.1-m1.9`) y Ajustes.

### `1.8.0-m1.9`
- **Upstream**: Fusión de `JaviLabarumDJ/mixxx-android` **`v1.9.0-android`** (Groove Station, nueva SamplerStation de 16 pads, Smart AutoDJ, mejoras de Audio USB y MIDI Android).

### `1.7.0`
- **UI**: Rediseño de [`DmxLightRack.qml`](res/qml/DmxLightRack.qml) como consola visual de luces (monitor RGBW/Láser/Pan en vivo, pestañas por categoría y ocultado de escenas internas `_S*`).

### `1.6.0`
- **Feature**: Driver USB directo para **uDMX** (`UdmxHelper.java`), importador QLC+ (`QmlDmxProxy`), proyecto [`show_luces.qxw`](res/lights/show_luces.qxw) embebido y autocargado, y controles MIDI `[DMX],*`.

### `1.5.0`
- **UI**: Selector táctil de color por Hot Cue ([`HotcuePopup.qml`](res/qml/HotcuePopup.qml) + [`HotcueAndStem.qml`](res/qml/Deck/+android/HotcueAndStem.qml)) al hacer clic derecho o pulsación larga en todas las skins.

### `1.4.0`
- **Feature**: Paleta global **Serato DJ Pro** activada por defecto (`auto_hotcue_colors = true`) para toda la app y todas las controladoras.

### `1.3.0`
- **Hardware**: Mapeo completo de **Reloop Ready** medido sobre hardware real (234 controles, 38 salidas LED, pitch 14-bit, 8 modos RGB).

### `1.2.0`
- **Branding**: Crédito `by Dosindividuos` en pantalla de carga e icono personalizado negro/blanco.

### `1.1.0`
- **Hardware & UI**: Mapeos iniciales para `Reloop RP-8000 MK2`, `Arturia MiniLab Mk2/Mk3` y expansión de [`LearnController.qml`](res/qml/LearnController.qml) (`Stems`, `Samplers 1–16`, `Effect Units`, `Beatloops` y `FREE LEARN`).

### `1.0.0`
- **Base**: Clon inicial de `JaviLabarumDJ/mixxx-android` (`v1.8.0-android`).
