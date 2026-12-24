v2.5.27-beta.6-m1.12.0 (Actual)
- Corrige fallo de Automix en Deck 2: en Android (modo 2 decks), activar Automix ahora asegura que Deck 1 este asignado a LEFT y Deck 2 a RIGHT para evitar que cargue y reproduzca en el Deck 4 oculto.
- Prioriza siempre Deck 1 y Deck 2 en AutoDJProcessor::getLeftDeck() y getRightDeck() bajo Android.

v2.5.27-beta.5-m1.12.0
- Corrige el cierre en pantalla de carga de beta.4 por discrepancia de ABI en kiss_fft_scalar y mueve los buffers FFT fuera del stack.

v2.5.27-beta.4-m1.12.0
- Nuevo analizador de espectro FFT real en vivo (20 Hz - 20 kHz) en EQ Color y rediseño de Control en Vivo a 5 columnas con scroll horizontal.
