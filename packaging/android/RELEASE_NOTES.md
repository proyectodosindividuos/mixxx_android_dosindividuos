v2.5.18-m1.12.0 (Actual)
- Fix definitivo de reinicios SIGSEGV al cargar o borrar slipmats: migrado slipmatGridView a ListModel nativo (append/remove de 1 solo item sin reconstruir la grilla ni destruir OpacityMask).
- Eliminado bloque Connections redundante en slipmatGridView que disparaba null pointer en QQmlConnections::connectSignalsToMethods.

v2.5.17-m1.12.0
- MIDI Learn en PAD TACTIL XY y FX Station + editor circular de Slipmats con mascara OpacityMask, zoom 50%-400% y guardado real.

v2.5.16-m1.12.0
- Fix de recorte derecho en Preferencias, fisica independiente plato/slipmat en ReloopDeck y FX1/FX2 por defecto persistentes con Favoritos.
