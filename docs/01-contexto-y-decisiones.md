# 01 · Contexto y decisiones

## Contexto

Kevin quiere una app de IPTV para Android y Windows que sea rápida, intuitiva, fácil de usar y que se vea bien. Reproduce canales en vivo de su proveedor mediante listas M3U o Xtream Codes, con guía de programación (EPG), favoritos y búsqueda. Películas y series (VOD) se agregarán pronto, después de la primera versión. La versión web y LG webOS quedan para fases futuras.

## Decisiones

| # | Decisión | Fecha | Quién |
|---|---|---|---|
| D1 | Proyecto `iptv-app`: app de IPTV para Android y Windows, rápida, intuitiva, fácil de usar y con buen diseño | 2026-12-30 | Humano |
| D2 | Stack Flutter + `media_kit` (libmpv) solo para Android y Windows; el reproductor queda detrás de una interfaz `Reproductor` para permitir web después. El humano delegó la elección entre Flutter y PWA; el arquitecto eligió Flutter y el humano lo confirmó | 2026-12-30 | Humano |
| D3 | Alcance v1: M3U (URL o archivo), Xtream Codes, canales en vivo, EPG XMLTV, favoritos, búsqueda, reproductor, buen diseño. Fuera de la v1: películas y series (fase futura), grabación, Chromecast, cuentas o backend propio, DRM, iOS/macOS/Linux | 2026-12-30 | Humano |
| D4 | Documentos, comentarios, commits y textos en español; identificadores en español sin tildes | 2026-12-30 | Humano |
| D5 | Agentes: solo OpenCode. Revisor independiente: sí | 2026-12-30 | Humano |
| D6 | Puertas reservadas al humano: cambios de alcance, costos, seguridad, borrar datos e instalar SDKs o dependencias nuevas | 2026-12-30 | Humano |
| D7 | Datos reales: aún no hay M3U/EPG; el humano los conseguirá. Las URLs con credenciales y las listas reales son sensibles: no entran al repositorio | 2026-12-30 | Humano |
| D8 | Sin plazos; prioridad eficiencia y velocidad | 2026-12-30 | Humano |
| D9 | Calidad mínima medible: ver `docs/02-alcance-y-calidad.md` | 2026-12-30 | Humano |
| D10 | Plataformas mínimas: Android 8.0+ (API 26) y Windows 10/11 de 64 bits | 2026-12-30 | Humano |
| D11 | Fase 0 dividida: F0-01 entorno y proyecto base; F0-02 datos reales (bloqueada hasta tener la lista). PF0 no se cierra sin F0-02 | 2026-12-30 | Humano |
| D12 | Entorno: Flutter lo instala el humano; se instala VS 2022 Build Tools con C++; `git init` en la raíz; agregar `adb` al PATH e instalar `cmdline-tools` si hace falta | 2026-12-30 | Humano |
| D13 | Xtream Codes incluido desde la v1 | 2026-12-30 | Humano |
| D14 | Versión web (PWA) y LG webOS: fases futuras; web primero y webOS evaluado después | 2026-12-30 | Humano |
| D15 | Hechos externos (versiones, requisitos, CORS/códecs del proveedor, API Xtream, webOS): por verificar con fuente y fecha antes de darlos por ciertos | 2026-12-30 | Arquitecto |
| D16 | EPG: opción A. La app acepta cualquier XMLTV por URL o archivo y muestra "Sin programación" cuando un canal no tiene coincidencia; la cobertura depende de la fuente que cargue el usuario | 2026-12-30 | Humano |
| D17 | Xtream Codes: opción A. F1-03 se implementa contra la API estándar y se ajusta cuando el humano consiga una cuenta real; sin cuenta, los endpoints quedan "no verificados" | 2026-12-30 | Humano |
| D18 | Datos de desarrollo: listas públicas de iptv-org `cl.m3u` y `spa.m3u`; los huecos que no cubren (credenciales en URL, `#EXTGRP`, Xtream) se cubren con pruebas sintéticas en la fase 1. Listas y cuentas reales se prueban en local y no entran al repositorio | 2026-12-30 | Humano |

## Glosario

- **Lista M3U:** archivo o URL con canales (nombre, logo, grupo y URL del stream).
- **Xtream Codes:** API de proveedores IPTV con servidor, usuario y contraseña; entrega categorías, canales en vivo y, más adelante, VOD.
- **EPG:** guía electrónica de programación en XMLTV (canales y programas con horario).
- **VOD:** películas y series bajo demanda; fuera de la v1.
- **Zapping:** cambiar de canal rápidamente.
- **Reproductor:** interfaz interna que abstrae el motor de video (`media_kit` hoy; `<video>` + hls.js en la futura web).
