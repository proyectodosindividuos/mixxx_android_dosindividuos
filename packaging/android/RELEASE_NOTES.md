### Novedades (v2.3.8-m1.9)
- **Carga completa de DI Pocket en Android:** Corregidas las rutas QML (`assets:/qml/Skins/DI Pocket/...`) en `Deck.qml`, `Mixer.qml` y `MainWindow.qml` para que `PocketDeck`, `PocketMixer` y la textura metálica `chassis_bg.png` carguen al instante sin errores.
- **Lista de skins sin recortes:** Ajustado el posicionamiento vertical de `ComboBox.qml` en pantallas horizontales para que todas las skins (`Classic`, `Booth`, `DI DJ Mobile`, `DI Pocket`, `Lite`) se muestren completas sin cortarse.

### Novedades (v2.3.7-m1.9)
- **Assets 3D de DI Pocket incluidos en el APK:** Agregados los 13 recursos PNG 3D de `DI Pocket` (`chassis_bg.png`, `mixer_perforated_bg.png`, perillas 3D, faders estudio, keycaps 3D, botones Play/Cue y jogwheel blanco mate) que habían sido omitidos por `.gitignore`.
- **Legibilidad total en Preferencias y Selector de Skins:** Corregido el contraste de texto en `ComboBox.qml` y en `DI Pocket` (`Theme.white` / `textColor`) para que todos los textos y la lista de skins (`Classic`, `DI Pocket`, `DI DJ Mobile`, `Booth`, `Lite`) sean 100% legibles.

### Novedades (v2.3.6-m1.9)
- **Corrección definitiva del congelamiento al cargar pistas:** Activada la migración SQLite v41 (`record_label`), corregida la recuperación de pistas existentes en `track_locations` y eliminado el auto-deadlock en `GlobalTrackCache` al fallar una consulta.

### Novedades (v2.3.8-m1.9)
- **Carga completa de DI Pocket en Android:** Corregidas las rutas QML (`assets:/qml/Skins/DI Pocket/...`) en `Deck.qml`, `Mixer.qml` y `MainWindow.qml` para que `PocketDeck`, `PocketMixer` y la textura metálica `chassis_bg.png` carguen al instante sin errores.
- **Lista de skins sin recortes:** Ajustado el posicionamiento vertical de `ComboBox.qml` en pantallas horizontales para que todas las skins (`Classic`, `Booth`, `DI DJ Mobile`, `DI Pocket`, `Lite`) se muestren completas sin cortarse.

### Novedades (v2.3.7-m1.9)
- **Assets 3D de DI Pocket incluidos en el APK:** Agregados los 13 recursos PNG 3D de `DI Pocket` (`chassis_bg.png`, `mixer_perforated_bg.png`, perillas 3D, faders estudio, keycaps 3D, botones Play/Cue y jogwheel blanco mate) que habían sido omitidos por `.gitignore`.
- **Legibilidad total en Preferencias y Selector de Skins:** Corregido el contraste de texto en `ComboBox.qml` y en `DI Pocket` (`Theme.white` / `textColor`) para que todos los textos y la lista de skins (`Classic`, `DI Pocket`, `DI DJ Mobile`, `Booth`, `Lite`) sean 100% legibles.

### Novedades (v2.3.6-m1.9)
- **Corrección de carga en DI Pocket:** Corregida la instanciación QML de `PocketDeck` y `PocketMixer` (`Loader`, `backgroundSource`, `fg`/`bg`, `InfoBar`, `DualDeck.slaveDecks`) para renderizar la skin completa en los 4 modos (`MIX`, `2D`, `1D1`, `1D2`).

### Novedades (v2.3.5-m1.9)
- **Nueva skin DI Pocket (Hardware Metálico 3D):** Chasis en aluminio cepillado metalizado, Mixer perforado con perillas negras 3D, perilla `FILTER` grande plateada/naranja, faders estilo estudio con pista fina (`2px`) y cabezas neutras, vúmetro OLED segmentado de 4 zonas (`Cyan/Verde/Amarillo/Rojo`), botones circulares `CUE` rojo / `PLAY` verde en orden `SYNC - CUE - PLAY`, Hotcues 3D en vista superior 90° y botones de pre-escucha `🎧 CUE`.
- **Vista 1 Deck Manual (sin requerir LINK):** El botón `MIX` de la barra superior ahora cicla entre `MIX` → `2D` → `1D1` → `1D2` en todas las skins, mostrando el Deck activo a ancho completo con waveforms apiladas al 70% / 30%.

### Novedades (v2.3.4-m1.9)
- **Carga fluida en DECK 1 y DECK 2:** Al tocar DECK 1 o DECK 2 dentro de la biblioteca se carga la pista sin congelarse y regresa automáticamente al Deck.
- **Jogwheels en skins personalizadas:** Corregida la ruta de imágenes de los platos en DI DJ Mobile y DI Pocket.

### Novedades (v2.3.3-m1.9)
- **Descarga silenciosa de actualizaciones:** Silenciado el sonido repetitivo de notificación del sistema mientras se descarga una nueva versión desde la app.

### Novedades (v2.3.2-m1.9)
- **LOAD instantáneo sin congelamiento:** Eliminada la librería duplicada en modal; al pulsar LOAD se abre directamente la librería única con cambio de Deck y cierre rápido.

### Novedades (v2.3.1-m1.9)
- **Carga rápida de pistas sin congelamiento:** Corregido el relayout síncrono al pulsar LOAD y activada la carga asíncrona bajo demanda del selector de pistas.

### Novedades (v2.3.0-m1.9)
- **Nueva skin DI DJ Mobile (HandSketch):** Skin seleccionable en Ajustes con papel texturizado, perillas rotatorias a tinta, caps de fader, botones achurados y jogwheels dibujados giratorios en las 3 vistas.

### Novedades (v2.2.2-m1.9)
- **Estética orgánica unificada en 1 Deck y 2 Decks sin Mixer:** Botones, pads, paneles y chasis reconstruidos con las texturas hardware reales del skin Classic de Mixxx Android.
- **Nombres propios limpios:** Eliminadas referencias a marcas de terceros en vistas y títulos internos.

### Novedades (v2.2.1-m1.9)
- **Samplers sin congelamiento:** La carga de audio y extracción desde video ahora se procesan en segundo plano sin bloquear la app.
- **Pantalla completa sobre cámara:** La interfaz cubre el 100% de la pantalla alrededor del lente frontal, ajustando solo la barra superior.

### Novedades (v2.2.0-m1.9)
- **Samplers Pro (8 pads y 20 bancos):** Bancos temáticos personalizables, ganancia individual por pad (0%–200%) y Master general (0%–100%).
- **Audio desde video y lanzadores:** Carga audio de videos MP4/MOV/MKV y elige modo Trigger, Toggle o Hold por cada pad.
- **Recorte visual de samples:** Editor de inicio y fin sobre la onda con vista previa antes de disparar.
- **Deck compacto y LINK Hub:** Datos del plato sin recortes y mini platos de Esclavos girando en vivo en el Maestro.

### Novedades (v2.1.5-m1.9)
- **Ondas apiladas en LINK:** Visualiza tu onda y la del otro deck alineadas en tiempo real.
- **Plato completo en Esclavo y FX1–FX4:** Control directo de efectos y plato en modo un solo deck.
- **Librería mejorada:** Columna real Sello (Label), selector Key (Camelot/Notas), anchos táctiles y carga rápida a Auto DJ.
