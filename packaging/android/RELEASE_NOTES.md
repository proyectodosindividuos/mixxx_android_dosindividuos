### Novedades y mejoras
- **Mapeo Reloop RP-8000 MK2 corregido con notas reales:**
  - Corregidos los 4 botones de modo (`CUE/SAVED/USER1`, `SMPL/PITCH/USER2`, `LOOP/ROLL/SLICE`, `SHIFT`) usando sus notas MIDI reales (`0x00, 0x0D, 0x0B, 0x09, 0x0F, 0x05, 0x08, 0x0A`) en los canales `6–9` (`0x95–0x98`) y `12–15` (`0x9B–0x9E`).
  - Eliminado el cruce donde `LOOP` (`0x05`) y `ROLL` (`0x08`) eran capturados como pads y disparaban hotcues/reproducción.
  - Pads exclusivamente en `0x14–0x1B` (normal) y `0x1C–0x23` (shift), y añadidos los códigos reales de `TRAX Push / Back` (`0x9F 0x02/0x03/0x07`).
