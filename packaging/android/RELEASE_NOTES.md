v2.5.32-m1.12.0 (Actual)
- Optimizacion de rendimiento en skin Reloop con la misma apariencia visual: elimina 24 shaders ColorOverlay FBO en pads RGB.
- Cachea la mascara circular del slipmat en GPU y limita sourceSize en PNGs grandes para reducir ~4x el uso de VRAM.
- Baja el timer del plato a 30 FPS con delta real y detiene el timer en pausa en vista 1D para liberar CPU en qtMainLoopThread.

v2.5.31-m1.12.0
- Optimiza timer de etiquetas de onda (40 ms), desactiva escaneo Rekordbox cada 30 s, buffer BT 1920 frames y fix binding loop.

v2.5.30-m1.12.0
- Mantiene vivo el stream nativo de Android durante eventos Bluetooth, evitando bloqueos UI y estancamiento de AutoMix.
