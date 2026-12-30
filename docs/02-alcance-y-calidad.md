# 02 · Alcance y calidad

## Alcance de la v1

**Entra:**
- Listas M3U por URL o archivo local.
- Xtream Codes (servidor, usuario y contraseña) para canales en vivo.
- Canales en vivo con grupos o categorías, logos con caché y zapping.
- Guía EPG XMLTV (URL o archivo): programación actual y siguiente.
- Favoritos y búsqueda de canales.
- Ajustes: gestionar listas, refrescar EPG y preferencias de reproducción.
- Android 8.0+ (API 26) y Windows 10/11 de 64 bits.
- Interfaz adaptable a móvil y escritorio, navegable con teclado en PC.

**No entra en la v1:**
- Películas y series (VOD): fase futura, prioritaria después de la v1.
- Grabación, Chromecast, cuentas o backend propio, DRM.
- iOS, macOS y Linux nativos.
- Versión web y LG webOS: fases futuras.

## Calidad mínima medible

| Criterio | Umbral | Cómo se mide |
|---|---|---|
| Pruebas de lógica | En verde: parseo M3U, EPG, Xtream, favoritos y búsqueda | `flutter test` |
| Arranque | ≤ 3 s hasta ver la lista de canales | Medición en dispositivo y equipo reales, build release |
| Cambio de canal | ≤ 2 s en red normal | Medición con lista real; se anotan red y resultado |
| Lista grande | 10.000 canales navegables y búsqueda < 300 ms | Prueba de rendimiento con lista sintética de 10.000 canales |
| Estabilidad | Sin cierres inesperados en Android ni en Windows | Recorrido manual guiado por lista de verificación |
| Accesibilidad y uso | Contraste suficiente, áreas táctiles cómodas, navegable con teclado en PC | Revisión visual y recorrido con teclado |

Las cifras se miden con evidencia (comando, cronómetro o registro) y se anotan en `estado.md`. "Red normal" se define al medir en la fase 4: se anotan velocidad y proveedor usados; hasta entonces el umbral es un objetivo.

## Datos y privacidad

- Las URLs de listas M3U y las credenciales Xtream son sensibles: viven solo en el dispositivo del usuario, nunca en el repositorio ni en documentos.
- Los ejemplos de pruebas y documentos usan datos ficticios y se rotulan como tales.
- No hay backend propio: la app no envía datos a servidores nuestros.
- Al pedir ayuda por un fallo, el humano comparte solo fragmentos anonimizados (sin usuario, contraseña ni dominio del proveedor).

## Plataformas

- Android 8.0+ (API 26), teléfonos y tablets.
- Windows 10/11 de 64 bits.
