Novedades (v2.4.16-m1.12.0)
• Sincronización bidireccional Serato BeatGrid (fijo y variable): al cargar una pista con tag `Serato BeatGrid` (MP3/FLAC/M4A), Mixxx importa sus marcadores y cambios de tempo reales; al pulsar `Guardar` en el Editor de Anclas, reescribe el tag `Serato BeatGrid` dentro del archivo para mantener PC y Android sincronizados.
• `COMPÁS` y `BEAT` reales en el Editor de Beatgrid: ahora insertan/ajustan beats reales directamente sobre la onda RGB y actualizan el `BeatMap-1.0` al instante.
• Acceso directo sin paso intermedio `ANCLAS`: en `Reloop` y `DI Platinum`, la pestaña `GRID` (junto a `LOOP`) muestra directamente `INICIO`, `COMPÁS`, `BEAT`, `BORRAR`, `← AJ / AJ →`, `< MV / MV >`, `×2 / ÷2`, `✕ / OK`. Además, tocar el `BPM` despliega `BeatgridEditorBar` (con botón `⇄ Serato`) en `Reloop`, `DI Platinum` y `Classic`.

Novedades (v2.4.15-m1.12.0)
• Texto rojo sangre (#dc2626) en Biblioteca para pistas reproducidas en la sesión actual: sin fondo rojizo, lectura O(1) compatible con proxies intermedios y actualización en caliente en todas las columnas visibles al reproducir una pista.
• Editor de Beatgrid Dinámico por Anclas (BeatMap-1.0, cero cambios de esquema SQLite): nuevo botón `ANCLAS` en el modo `GRID` de `Reloop` y `DI Platinum` que abre `BeatgridEditorBar` (`Anclar Inicio`, `Compás`, `Beat`, `Eliminar`, `Ajustar ←/→` solo sobre el tramo posterior sin alterar anclas previas, `Mover </>`, `Cancelar` y `Guardar`), con esquinas técnicas de 6–8 px.

Novedades (v2.4.14-m1.12.0)
• Jerarquía real de Crates y Subcrates estilo Serato: CrateFeature ahora agrupa nombres tipo `Padre ▸ Hijo` / `Padre%%Hijo` en nodos desplegables reales con flecha (acoplar/desacoplar por grupos), con búsqueda recursiva para selección y actualización.
• Eliminado el hueco negro en el panel lateral de Biblioteca: `rowHeightProvider` colapsa la sección raíz `Listas de reproducción` / `Playlists` a exactamente 0 px.
• Cero botones/switches ovalados (regla 6–10 px): `RatioChoice.qml` (incluyendo `SOUNDTOUCH`), botones de estado y guías pasan de forma de píldora a esquinas técnicas de 6–8 px.
• Preferencias más limpias: guía `TIMECODE / DVS` compactada dentro de `InfoBubble (i)`, guía de conexión en `Controladoras DJ` cerrada por defecto, y eliminado el duplicado de `Autocompletar búsquedas` en `Interfaz` (se conserva en `Librería`).
• Limpieza definitiva de `DI Pocket` y `DI DJ Mobile`: eliminados los 11 SVGs huérfanos en `res/images/skins/DI_DJ_Mobile/` y añadida limpieza automática de caché en `build.gradle` para que nunca reaparezcan en la lista de skins.

Novedades (v2.4.13-m1.12.0)
• Corrección crítica de arranque: corregida la referencia QML `Skin.InfoBubble` → `InfoBubble` en `SoundHardware.qml` que dejaba bloqueada la app en la pantalla de carga ("Optimizando controles DJ") en v2.4.12.

Novedades (v2.4.12-m1.12.0)
• Preferencias compactas con tooltips flotantes (i): eliminado el botón AVANZADO duplicado, ocultadas las 4 pestañas vacías, compactados los perfiles rápidos de audio a 1 sola fila (Móvil / BT y Controladora DJ) para ver la matriz de audio de inmediato, y pobladas las pestañas Mixer y FX (curva de crossfader, Aditiva/Const. Pwr, Hamster y estado de 48 ClubFX + 9 Sound Color FX) y Analizador (BPM, Key Camelot, ReplayGain, TrackSense).
• Crates estilo Serato en Biblioteca: botones actualizados a + Crate / + Grupo / + Smart, ocultada la sección Listas de reproducción, insignia SMART en azul sobre Smart Crates importados, y nuevo botón + CRATE ▾ en la barra inferior conectado a la API C++ (addTrackToCrate / crates / isSmartCrate) con sincronización automática a _Serato_.
• Integración selectiva v1.12.0-android: traducciones actualizadas (ES, FR, IT, PT), permisos de entrada de audio (Oboe/RECORD_AUDIO), mappings actualizados (Hercules Starlight/Inpulse 200-500, Numark Mixtrack/Party Mix, Pioneer DDJ-200/400/SB3) sin tocar mappings propios, y reducción de ~39 MB en el APK excluyendo estilos Qt no usados.

Novedades (v2.4.11-m1.11.4)
• Corrección crítica de arranque: solucionado error sintáctico de color en TrackList.qml que dejaba bloqueada la app en la pantalla de carga en v2.4.10.
• Rango de Pitch unificado (±8% → ±16% → ±50%): un solo botón ancho completo con código de color por intensidad (±8% cian, ±16% ámbar, ±50% rojo/coral), soporte MIDI Learn y LINK Esclavo en Reloop, DI Platinum y Classic.
• Notación Key Camelot (1A–12B) en tiempo real con rueda armónica de colores: los Decks muestran el tono en formato Camelot (actualizado al variar el pitch) con color armónico oficial, y la Biblioteca usa Camelot por defecto.
• AutoMix claro con selector directo LISTA / CAJA ▾: elige cualquier Playlist o Caja directamente dentro de AutoMix para reemplazar la cola y revisarla antes de activar en DJ, con indicador siempre visible de la fuente cargada y botón VACIAR fijo.
• Sincronización bidireccional de Crates _Serato_ (PC ↔ DriveSync ↔ Android): lee automáticamente /storage/emulated/0/Music/_Serato_/Subcrates (*.crate) y SmartCrates (*.scrate) dentro de tus Cajas nativas y AutoMix, y al editar Cajas en Android reescribe el archivo .crate preservando rutas de Windows y pistas solo-PC.

Novedades (v2.4.10-m1.11.4)
• Nueva skin DI Platinum (Aluminio Modular Color): chasis en aluminio anodizado mate, perillas 3D giratorias codificadas por color (HIGH azul, MID verde, LOW naranja, FILTER blanca, GAIN plata), plato grafito perforado giratorio con visor OLED grande de tiempo, 8 pads 1:1 cuadrados con domo táctil, faders neutros con línea blanca y paridad completa con Classic (reemplaza a DI Pocket y DI DJ Mobile con migración automática y aislamiento total de Preferencias/Librería).
• AutoMix a pantalla completa sin ondas superiores: al entrar a AutoMix desde CTL, DJ o LIB se ocultan automáticamente las ondas RGB superiores para visualizar toda la cola y controles sin recortes, restaurándolas al volver a Biblioteca o Decks.
• Skin Reloop 100% MIDI mapeable: todos los controles táctiles de ReloopDeck y ReloopMixer (LOAD, Beatjump Size, Stems 1–4, Loops 1–8, Beatgrid, plato Jog, rango de Pitch ±8/±16 y asignación 1/2 del Crossfader) ahora se mapean directamente desde MIDI Learn.
• Sistema visual unificado en Preferencias, Librería, Efectos y AutoMix: tarjetas, botones, desplegables e iconos coherentes para uso táctil limpio en móvil y tablet.

Novedades (v2.4.9-m1.11.4)
• Módulo de pads rediseñado en skin Reloop: marco ajustado al milímetro a los 8 pads cuadrados 1:1 (eliminando el espacio negro vacío en CUE y LOOP) y botones de modo (`CUE`, `STEM`, `LOOP`, `GRID`) más altos y cómodos al tacto.

Novedades (v2.4.8-m1.11.4)
• Corrección crítica de carga en skin Reloop: corregido `font.pixelSize` decimal (6.5 / 8.5 → enteros 7 / 9) que impedía cargar los Decks en Qt QML desde v2.4.6.
• Lista desplegable de Filtro más ancha (`popupWidth: 185` en Reloop y Classic): ahora se leen los nombres completos de todos los efectos Color FX (`Color Gate Comp`, `Color Dub Echo`, `Color Filter`, etc.) sin recortar con `...`.

Novedades (v2.4.7-m1.11.4)
• Iconos vectoriales nítidos en skin Reloop: botón `PLAY`/`PAUSE` ahora renderiza triángulo vectorial blanco en pausa y barras vectoriales verdes de Pausa al reproducir (sin depender de fuentes Unicode de Android).
• Iconos blancos Tabler en Reloop: botón `EJECT` ampliado con icono vectorial blanco (`player-eject.svg`) y botones `CUE` (PFL) en Deck y Mixer con icono vectorial blanco de audífonos (`headphones.svg`).

Novedades (v2.4.6-m1.11.4)
• Corrección geométrica en skin Reloop: cálculo euclidiano exacto del radio del plato frente a los 4 botones redondos de las esquinas (`PLAY`, `CUE`, `SYNC`, `DVS`), garantizando ≥ 5 px de margen libre real sin ningún solapamiento en cualquier resolución.

Novedades (v2.4.5-m1.11.4)
• Perillas giratorias reales en todas las skins 3D (Reloop, DI Pocket, DI DJ Mobile): ahora gira la propia imagen PNG/SVG del knob sobre su eje y se elimina el puntero sintético duplicado que confundía la posición real.
• Skin Reloop optimizada: plato estroboscópico ampliado a toda la altura, logo oficial de Reloop vectorial blanco sin fondo (transparente sobre el vinilo), 4 botones redondos 1:1 en las esquinas del plato (SYNC arriba-izq, DVS arriba-der, CUE abajo-izq más grande y PLAY abajo-der el más grande), botones dedicados `IN` y `OUT` para loop manual real, fader de pitch de altura completa sin BPM duplicado y tonalidad musical real (`keyText`) en el InfoBar.

Novedades (v2.4.4-m1.11.4)
• Skin Reloop refinada: plato 100% limpio (sin relojes ni marcas extra) con el logo oficial de Reloop saliendo radialmente desde el centro hacia el borde girando con el vinilo; eliminados el botón duplicado `Q` (ya está en la TopBar), el `%Pitch` encima del fader y el rótulo `RP-8000 MK2` debajo del pitch.
• Barra superior de Deck más amplia en Reloop (`BPM/%Pitch`, `Tiempo`, `Key`, `🎧 CUE`, `LOAD`, `⏏`) sin títulos cortados.
• Título y artista completos sobre la onda de sonido (a la izquierda, justo debajo de los 4 indicadores de beat/compás) en todas las skins en vista DJ táctil.

Novedades (v2.4.3-m1.11.4)
• AutoMix en Vista DJ: al activar AutoMix la app pasa automáticamente a la vista de Decks y muestra una mini barra discreta debajo de la barra superior (`● AUTOMIX`, siguiente pista, `MEZCLAR AHORA`, `SALTAR`, `COLA`, `STOP`) sin tapar platos ni controles.
• Pestaña AutoMix integrada en la Biblioteca: reemplaza el modal flotante por una vista nativa en el panel lateral (`⚡ AutoMix`) con una sola fila limpia de controles, ajustes de transición compactos y lectura rápida (ventana de 200 filas para abrir al instante).
• Agregado seguro y anti-duplicados a AutoMix: menú `+ AUTO ▾` para añadir pistas seleccionadas (soporta selección múltiple), poner como Siguiente o cargar una Playlist/Caja reemplazando la cola y activando AutoMix en Vista DJ, evitando duplicados y cargas accidentales de toda la colección.
• Biblioteca más limpia: retirados el botón `RB XML` y el diálogo `Export as Rekordbox XML` de la barra inferior.

Novedades (v2.4.2-m1.11.4)
• Corrección crítica de arranque rápido y fluidez total: eliminada la carga de pistas desde disco dentro de `PlayedInSession` en el hilo principal de la interfaz (caía el CPU al 68% y 964 MB de RAM en bibliotecas grandes); ahora el resaltado en rojo sangre lee directamente la caché en memoria en 0 ms.
• Primera pantalla de carga horizontal limpia: restaurada la orientación inicial `sensorLandscape` en el manifiesto para evitar el recorte del logo MIXXX y la re-rotación brusca al abrir la app (manteniendo el selector dinámico Auto / Horizontal / Vertical para LABARUM, Booth y Lite).
• Limpieza de arranque en QML: corregidos `ReferenceError: SafeArea is not defined` en `main.qml` y `cell is not defined` en la columna Key de `SourceTree.qml`.

Novedades (v2.4.1-m1.11.4)
• Biblioteca ampliada hasta debajo de la barra superior: ocultada la franja de Decks minimizados y unificada la barra de búsqueda en una sola fila compacta con RESET, Todo/Lista, cerrar (×) e icono limpio de panel lateral.
• Columnas independientes 1 por 1 y menú contextual: Título (220 px) y Artista (160 px) ahora tienen ancho fijo independiente; arrastrar cualquier columna ya no altera las demás, y el menú de columnas se abre con clic derecho o pulso prolongado sobre cualquier encabezado.
• Iconos SVG Tabler + Phosphor integrados en res/qml/images/icons/ para eliminar recuadros de fuentes en Android.

Novedades (v2.4.0-m1.11.4)
• Motor de 48 efectos ClubFX + 9 Sound Color FX bipolares: 39 Beat FX sincronizados al tempo (incluye Back Spin, Release Echo y Beat Sync) y 9 Sound Color FX dedicados por canal (Color Filter, Jet, Crush, Noise, Pitch, Space, Dub Echo, Sweep y Gate Comp) con traducciones al español y fix universal de audio Beat FX en controladoras físicas.
• TrackSense v2, Magic Cues y AutoDJ Sections: análisis estructural automático de canciones (Intro, Verse, Drop/Chorus, Bridge, Outro), barra TrackSenseBar con Phrase Meter de 8 LEDs, Phrase Sync y Pre-Trigger, generación automática de Magic Cues y modo de transición Sections en AutoDJ.
• Audio sin cortes y estabilidad Android: pre-inicialización de scalers fuera del hilo de audio al cargar pistas, waveforms a mitad del refresco del panel, Jogs más fluidos, fix de permisos USB en Samsung y Xiaomi, Groove Station 2.0, Deezer 320 kbps y nuevos mapeos (Denon SC Live 4, Hercules Inpulse 300 MK2, DDJ-FLX10).
• MIDI Learn ampliado y nueva skin LABARUM: nuevas secciones de mapeo (ClubFX, Sound Color FX, Stems 1–4, Samplers 1–8, TrackSense, AutoDJ, Groove, XF OFF) y nueva skin opcional LABARUM con modo horizontal responsive, modo vertical con ondas RGB apiladas y accesos propios LINK y DMX.
• Selector de orientación con protección de skins: selector Auto / Horizontal / Vertical en Ajustes → Interfaz (Horizontal por defecto), con bloqueo automático horizontal en Reloop, DI DJ Mobile, DI Pocket y Classic para evitar deformaciones, y soporte vertical completo en LABARUM, Booth, Lite, Librería y Ajustes.
• Conserva intactas todas nuestras mejoras propias: Reloop por defecto al actualizar, audio Bluetooth A2DP a velocidad real 1.0x, pistas reproducidas en rojo sangre, LINK Maestro/Esclavo, DMX y actualizador in-app.

Novedades (v2.3.23-m1.9)
• Pistas reproducidas en rojo sangre: corregido el enlace del rol de reproducción en la lista de biblioteca para que toda la fila ya reproducida se marque en rojo sangre (#dc2626) con fondo sutil rojizo y se limpie al restablecer el set.

Novedades (v2.3.22-m1.9)
• Tema Reloop por defecto al actualizar: en el primer inicio de cada nueva compilación se selecciona automáticamente la skin Reloop (respetando cambios manuales posteriores dentro de la misma versión).

Novedades (v2.3.21-m1.9)
• Audio Bluetooth A2DP estable a velocidad real 1.0x: configurado modo Oboe multimedia con buffer de 2048 frames y frecuencia nativa 44.1 kHz / 48 kHz para que el audio salga por el radio del auto sin desviarse al parlante del teléfono ni acelerarse.

Novedades (v2.3.20-m1.9)
• Bluetooth a velocidad real y respaldo estable: restaurado el modo de reloj Oboe estándar para evitar reproducción acelerada por Bluetooth, y mejorado el respaldo automático de salida para conservar Bluetooth si un controlador USB conectado por hub no abre audio.

Novedades (v2.3.19-m1.9)
• Audio multimedia por Bluetooth para radio de auto: agregada MediaSession activa con metadatos de pista, foco de audio multimedia y detección automática en caliente de salidas Bluetooth A2DP con modo Oboe estándar.

Novedades (v2.3.18-m1.9)
• Mixer íntegro en Reloop (arquitectura de 4 columnas estilo Classic): perillas HIGH, MID, LOW, FILTER (plateada con aro cian) y GAIN con escalado 1:1 limpio sin solapamientos, selector QuickFX, faders de volumen altos con VU LED vertical, botones 🎧 CUE y crossfader completo con asignación 1/2.

Novedades (v2.3.14-m1.9)
• Corrección definitiva al volver a Classic desde DI Pocket (o cualquier otra skin): agregado `Theme.resetToDefaults()` determinista para restaurar siempre los fondos oscuros originales de pantalla, TopBar, Decks y Mixer sin que queden fondos claros ni recuadros residuales.

Novedades (v2.3.17-m1.9)
• Mixer íntegro en DI Pocket (estilo Classic): knobs grandes (26–32 px) de HI, GAIN, MID, LOW y FILT rodeando ambos faders de volumen y el vúmetro estéreo sin espacios vacíos.

Novedades (v2.3.16-m1.9)
• Arranque seguro sin cierres: corregido identificador duplicado en MainWindow al iniciar la aplicación.
• Incluye todas las mejoras de v2.3.15-m1.9 (knobs EQ/Filter limpios, cambio de vista estable MIX ↔ 2D ↔ 1D y pads cuadrados 1:1).

Novedades (v2.3.15-m1.9)
• Nueva skin Reloop (RP-8000 MK2 + ELITE): chasis negro anodizado 3D, platos estroboscópicos cromados 1:1 en orientación de cabina real, 8 pads RGB cuadrados (1:1) en bloque vertical, display BPM LED blanco de 7 segmentos, perillas EQ negras con base blanca, perillas TWEAK FX plateadas con aro LED cian, VU de 4 columnas y faders con línea cian.
• Endurecimiento multi-resolución en Reloop: todos los recursos PNG 3D (90° top-down) incluidos en el APK, alturas y anchos mínimos bloqueados para evitar recortes en cualquier pantalla y paridad 100% con Classic (SYNC, CUE, PLAY, DVS, SLIP, Q, KEY, Beatjump, Loop IN/OUT, PFL 🎧 CUE, Eject, LINK y MIDI Learn).

Novedades (v2.3.17-m1.9)
• Mixer íntegro en DI Pocket (estilo Classic): knobs grandes (26–32 px) de HI, GAIN, MID, LOW y FILT rodeando ambos faders de volumen y el vúmetro estéreo sin espacios vacíos.

Novedades (v2.3.16-m1.9)
• Arranque seguro sin cierres: corregido identificador duplicado en MainWindow al iniciar la aplicación.
• Incluye todas las mejoras de v2.3.15-m1.9 (knobs EQ/Filter limpios, cambio de vista estable MIX ↔ 2D ↔ 1D y pads cuadrados 1:1).

Novedades (v2.3.15-m1.9)
• Knobs EQ y Filter limpios: ajustado el tamaño interno de las perillas HI, MID, LOW y FILT para evitar superposiciones en el Mixer.
• Cambio de vista estable (MIX ↔ 2D ↔ 1D1 ↔ 1D2): eliminado el bucle de encogimiento en todas las skins al cambiar entre vistas con y sin Mixer.
• Pads siempre cuadrados (1:1): los 8 pads de Hotcue conservan su proporción cuadrada exacta en todas las vistas.

Novedades (v2.3.12-m1.9)
• Ajuste multi-resolución: DI Pocket ahora se adapta automáticamente a la altura de cada pantalla sin estirarse ni recortar controles inferiores.
• Contraste garantizado en Biblioteca y Ondas: la lista de canciones y el fondo de las waveforms permanecen siempre en oscuro de alto contraste en cualquier skin.
• Líneas de recorrido en faders: visibles las pistas de 2 px detrás de los faders de volumen, tempo y crossfader.

Novedades (v2.3.11-m1.9)
• Proporciones finales en DI Pocket: cabezas de faders a escala real, Pad Bank de 8 pads visible, aro blanco del Jogwheel permanente y todos los controles inferiores (SYNC/CUE/PLAY y Crossfader) completos en pantalla.

Novedades (v2.3.10-m1.9)
• Proporciones exactas en DI Pocket: bloqueadas las alturas de InfoBar, barra de utilidades, CUE y Crossfader para que toda la interfaz quepa completa en pantalla sin estirarse.

Novedades (v2.3.9-m1.9)
• Skin DI Pocket corregida: ahora carga completos los Decks, el Mixer metálico 3D y sus controles en todos los modos (MIX, 2D, 1D1, 1D2).
• Preferencias y Biblioteca aisladas: la skin solo se aplica a la interfaz DJ; Configuración y Biblioteca conservan siempre el diseño oscuro Classic.
• Selector de skins completo: la lista desplegable muestra todas las skins sin recortarse desde cualquier skin.
• Columnas de Biblioteca independientes: al cambiar el ancho de una columna (Artista, Álbum, Género, etc.) las demás mantienen su tamaño.
• Notas de versión ordenadas: tipografía uniforme y desplazamiento únicamente vertical.

Novedades (v2.3.8-m1.9)
• Ajustes de rutas y posicionamiento inicial para DI Pocket y selector de skins.

Novedades (v2.3.7-m1.9)
• Recursos 3D de DI Pocket incluidos en el APK y mejoras de contraste en menús.

Novedades (v2.3.6-m1.9)
• Corrección del congelamiento al cargar pistas en DECK 1 y DECK 2.

Novedades (v2.3.5-m1.9)
• Nueva skin DI Pocket con estética industrial metálica 3D y vista manual de 1 Deck (MIX → 2D → 1D1 → 1D2).
