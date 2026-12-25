v2.5.31-m1.12.0 (Actual)
- Reduce la carga de CPU del hilo principal (qtMainLoopThread) optimizando el timer de etiquetas de onda (16 ms a 40 ms con cache de propiedades).
- Desactiva el escaneo automatico de USB Rekordbox cada 30 s que borraba y recreaba tablas SQLite en el hilo principal.
- Sube el buffer Bluetooth/sistema a 1920 frames (40 ms a 48 kHz) para eliminar el LED CPU rojo manteniendo USB DJ intacto en LowLatency.
- Corrige el binding loop QML de Loader.active en MainWindow.

v2.5.30-m1.12.0
- Mantiene vivo el stream nativo de Android durante eventos Bluetooth, evitando bloqueos UI y estancamiento de AutoMix.

v2.5.29-m1.12.0
- Enrutamiento nativo de audio Android (deviceId automatico) para Bluetooth A2DP.
