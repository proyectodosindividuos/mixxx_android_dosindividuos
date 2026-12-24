v2.5.27-beta.5-m1.12.0 (Actual)
- Corrige el cierre en pantalla de carga de beta.4 causado por discrepancia de ABI en kiss_fft_scalar (double en QueenMaryDsp vs float en el analizador FFT) y mueve los buffers FFT fuera del stack.
- Mantiene el static_assert en compilacion para blindar el tamano de kiss_fft_scalar.

v2.5.27-beta.4-m1.12.0
- Nuevo analizador de espectro FFT real en vivo (20 Hz - 20 kHz) en EQ Color y rediseño de Control en Vivo a 5 columnas con scroll horizontal.

v2.5.27-beta.3-m1.12.0
- Agrega boton LIBRE / ESCENA en Puntos del Salon y boton DETENER en Escenas (ambos con toggle) para volver a Control en Vivo.
