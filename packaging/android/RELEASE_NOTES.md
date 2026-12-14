### Novedades y mejoras (`v2.2.1-m1.9`)
- **Importación asíncrona de audio y video en Samplers (sin congelamientos):** la copia de archivos `content://` y la extracción de audio desde video (`SamplerAudioExtractor.java`) ahora corren en segundo plano (`QtConcurrent::run`), con buffer de escritura de `64 KB`, protección contra cuelgues de códec (`idleIterations`) e indicador `⏳ Procesando...` en el pad sin bloquear la interfaz.
- **Pantalla completa 100% sobre la zona de la cámara (`Qt 6.10 SafeArea`):** `ApplicationWindow` en `+android/main.qml` ahora fija `padding: 0` para que el fondo y las ondas cubran la franja del lente frontal sin bordes negros, y `topBar` ajusta su margen dinámico (`safeLeft` / `safeRight`) solo en el lado donde se ubica la cámara.

### Novedades y mejoras (`v2.2.0-m1.9`)
- **Samplers Pro (8 pads + hasta 20 bancos temáticos):** nueva barra superior de bancos temáticos (`+ BANCO`, renombrar y eliminar) con persistencia independiente en `sampler_banks.json`, **Master Gain** general de samplers (`0%–100%`) y ganancia individual por pad (`0%–200%`).
- **Audio desde video + Lanzador por pad (`TRG` / `TGL` / `HLD`):** ahora puedes cargar pistas de audio, canciones de la librería o extraer automáticamente el audio de archivos de video (`.mp4`, `.mov`, `.mkv`, `.webm`, `.3gp`, `.m4v`, `.avi`) mediante `SamplerAudioExtractor` (`MediaExtractor` + `MediaCodec`), y elegir el modo de disparo (`TRIGGER`, `TOGGLE` o `HOLD`) individualmente por pad.
- **Editor visual de recorte (`audiowave`):** editor en el menú de cada pad con forma de onda completa y manejadores táctiles de **Inicio** y **Fin**, botón **▶ Probar recorte** y **↺ Restablecer** para lanzar fragmentos exactos sin modificar el archivo original.
- **Rediseño compacto del Deck (`SeratoHardwareDeck`):** corregido el recorte de BPM, Pitch %, rango ± y Tiempo dentro del círculo del plato; eliminada la barra redundante fusionando Título/Artista sobre la vista previa de onda junto a `STACK`, `DVS` y `LOAD`.
- **LINK Hub en vivo:** los mini platos de los Esclavos ahora giran en tiempo real en la pantalla del Maestro y se eliminó el botón duplicado `Go Mixxx` dejando únicamente `✕ Cerrar`.

### Novedades y mejoras (`v2.1.5-m1.9`)
- **Franja de cámara frontal 100% aprovechada (`ExpandedClientAreaHint` + tema XML):** habilitado `Qt.ExpandedClientAreaHint` en `+android/main.qml`, tema `MixxxFullscreenTheme` (`shortEdges` / `always`) y reaplicación de `systemBars` en `MainActivity.onWindowFocusChanged()`, con margen seguro de `38` px en `topBar` para librar el lente frontal.
- **Ondas apiladas en modo LINK (70% propia / 30% otro deck):** `+android/MainWindow.qml` ahora muestra ambas ondas alineadas en la línea de tiempo para mezclar al compás igual que Pioneer Pro DJ Link cuando `showStackedWaveform` está activo.
- **Plato completo en Esclavo + 4 botones `FX1–FX4` MIDI-mapeables:** `SeratoHardwareDeck` se activa automáticamente en modo `singleDeckLinkMode` (mostrando el plato circular en cualquier resolución) y añade los 4 botones inferiores `FX1–FX4` 100% mapeables con **MIDI Learn** y sincronizados con el Maestro por LINK.
- **Barra Single Deck con Beatgrid y Stems directos (`Deck/+android/Toolbar.qml`):** botones `<`, `1` (anclar), `>`, `-`, `+` y `STM` en el espacio libre entre `DVS` y `Beatgrid`/`Eject`.
- **Librería: columna real `Sello (Label / TPUB)`, `Key` Camelot/Notas, anchos táctiles persistentes y Auto DJ:**
  - Nueva columna SQLite `record_label` leyendo `TPUB` de tus MP3, separada de `Agrupación` (`grouping`) y `Color`.
  - Título corto **`Key`** con rueda **Camelot** por defecto y selector **`[Key: Camelot | Notas]`** en el menú **Columnas**.
  - Anchos de columnas redimensionables arrastrando con el dedo y guardados al reiniciar (con `AutoDjOverlay` independiente).
  - **Long-press** sobre cualquier Crate o Playlist del panel lateral para agregar todas sus pistas a **Auto DJ**.
- **Corrección del congelamiento de UI en Automix:** eliminada la re-entrada `fetchMore -> rowsInserted -> autoDjQueueChanged` en `QmlMobileLibraryProxy` mediante coalescing asíncrono.

### Novedades y mejoras (`v2.1.4-m1.9`)
- **Pantalla completa Edge-to-Edge y fin del recorte derecho:** habilitado `LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES` con barras del sistema ocultas en `MainActivity` y `viewport` ajustado en `+android/main.qml`, aprovechando la zona de la cámara frontal sin recortar la parte derecha en teléfonos de alta resolución y dejando margen seguro en los botones de los extremos de la barra superior.
- **LINK Multi-Deck sin redundancias:** eliminada la IP del Master duplicada en la tarjeta Maestro, compactado el badge de rol (`MAESTRO · X` / `ESCLAVO D#` / `LIBRE`), retirado el `statusText` repetido del header y oculto el badge duplicado de transporte en la barra inferior.
- **Audio/DSP optimizado para eventos (Numark Scratch + PA):** auto-ruteo automático en **Mezcla Externa** (`Deck 1 -> CH 1-2`, `Deck 2 -> CH 3-4` a `48 kHz`) al detectar **Numark Scratch**, y motor **Keylock `RubberBand R3`** (`RubberBandR3ShortWindow`) por defecto.

### Novedades y mejoras (`v2.1.3-m1.9`)
- **Pads siempre iluminados al pulsar `SHIFT`:** Reloop Ready y RP-8000 MK2 ahora pintan también la capa `SHIFT` para ver siempre los Hotcues antes de borrarlos.
- **Quantize (`Q`) general y sincronizado en LINK:** eliminado el botón `Q` por deck; el `Q` superior gobierna los 4 decks y se sincroniza bidireccionalmente entre Maestro y Esclavo.
- **Indicador de Hotcue sin línea vertical:** muestra solo la etiqueta/color del Hotcue sin confundirse con las líneas del beatgrid.
- **Esclavo LINK 100% táctil y onda apilada en ambos teléfonos:** ya funciona detener/mover la onda con el dedo, saltar en la vista previa (`WaveformOverview`) y cola automática de descarga para mostrar la onda del otro deck.
- **Escalado real en Android (`+android/main.qml`):** ahora sí aplican **Auto / 75% / 85% / 100%** desde **Ajustes → Interfaz**, manteniendo visible el plato giratorio en teléfonos de baja resolución.
- **Hotcues en vivo en el Deck Esclavo (LINK):** sincronización directa sobre los `Cue` del `Track` (`createAndAddCue`, color, posición y etiqueta) para que los pads se iluminen y los marcadores aparezcan al instante en la onda del Esclavo al marcarlos desde el controlador del Maestro.
- **Backspin 1:1 en Reloop Ready:** calibración exacta del jogwheel (`JOG_TICKS = 256`, `JOG_ALPHA = 0.5`, `JOG_BETA = 0.015625`) igual al perfil de Windows para hacer backspins suaves y precisos.
- **Pistas reproducidas en rojo sangre y botón `↺ Reset`:** las canciones ya reproducidas en el set actual muestran su texto en **rojo sangre** (`#ef4444`) para distinguirlas al instante; el botón **`↺ Reset`** en la barra de Biblioteca restablece solo las recientemente reproducidas del set sin alterar el historial total de reproducciones (`timesplayed`).
- **Nuevo Centro de Red LINK (Pro DJ Link):** eliminada la telemetría redundante; ahora muestra un **Mapa visual de 4 Decks (`D1–D4`)** con **plato giratorio en vivo**, **alias editable del teléfono**, **latencia en `ms`** con botón *Probar latencia*, gestión remota de esclavos en el Maestro (mover Deck o desconectar), barra de descarga activa, ajustes rápidos y botón **`Go Mixxx`**.
- **Sincronización LINK mejorada en el Esclavo:** detección de `scratch2_enable` para congelar/mover la onda 1:1 con el jogwheel sin rebotes; sincronización en vivo de **Hotcues (`1–8`)** y **Loop activo**; y escalado visual de la onda según el **Gain (`pregain`)** tanto en local como en LINK.
- **Interfaz adaptada a baja resolución:** escalado proporcional automático en pantallas pequeñas (`< 840×390 dp`) + selector **`Escala de interfaz (Auto / 75% / 85% / 100%)`** en **Ajustes → Interfaz**, y barra superior deslizable horizontalmente.
- **Pantalla de Carga de Canción compacta y Columnas ordenables:** unificadas las 3 barras superiores en **una sola fila (36 px)** (`[☰ Panel] [DECK 1 ⇄ D2] [+ Música] [✕ Cerrar]`), buscador limpio con selector **`[Todo | Lista]`**, y menú **`Columnas`** con botones **`[▲]` / `[▼]`** para ordenar columnas y **Restablecer**.
