<!-- plan: fase_actual=1 idioma=es revisor=si -->
# Estado del proyecto

> Documento vivo. Los agentes agregan notas; el humano aprueba. Una tarea solo pasa a **Hecha** con el visto bueno del revisor y del humano.
> Estados: ⬜ Pendiente · 🟦 En curso · 🟨 En revisión · ✅ Hecha · ⛔ Bloqueada

**Última actualización:** 2027-01-02 · **Fase actual:** 1 (Datos y almacenamiento)

## Puertas

| Puerta | Qué decide | Estado |
|---|---|---|
| PF0 | Cierre de la fase 0: entorno listo y datos reales (M3U, EPG, Xtream) inspeccionados y decididos | ✅ |
| PF1 | Cierre de la fase 1 y aprobación de las tareas de la fase 2 | ⬜ |
| PF2 | Cierre de la fase 2 y aprobación de las tareas de la fase 3 | ⬜ |
| PF3 | Cierre de la fase 3 y aprobación de las tareas de la fase 4 | ⬜ |
| PF4 | Cierre de la v1 (fase 4): umbrales medidos y builds release aprobadas | ⬜ |
| PF5 | Cierre de películas y series (VOD) | ⬜ |
| PF6 | Cierre de la versión web | ⬜ |
| PF7 | Cierre de LG webOS | ⬜ |

Frase para registrar una puerta: *"Puerta X cerrada el AAAA-MM-DD por [nombre]: resultado ___, informe ___."*

## Hoja de ruta

Solo la fase actual tiene archivos de tarea. Las futuras son una línea hasta cerrar su puerta de fase.

| Tarea | Título | Estado | Depende de |
|---|---|---|---|
| [F0-01](tareas/F0-01-entorno-y-proyecto-base.md) | Verificar entorno, instalar herramientas y dejar el proyecto base compilando en Android y Windows | ✅ | — |
| [F0-02](tareas/F0-02-datos-reales-y-formatos.md) | Inspeccionar M3U, EPG y Xtream reales y fijar los formatos de entrada | ✅ | F0-01 |
| [F1-01](tareas/F1-01-modelo-de-datos-y-sqlite.md) | Modelo de datos y almacenamiento local SQLite | ✅ | F0-02 |
| [F1-02](tareas/F1-02-lector-m3u.md) | Lector de listas M3U (URL y archivo) | ✅ | F0-02, F1-01 |
| [F1-03](tareas/F1-03-cliente-xtream-codes.md) | Cliente Xtream Codes (canales en vivo) | ✅ | F0-02, F1-01 |
| [F1-04](tareas/F1-04-lector-epg-xmltv.md) | Lector de EPG XMLTV e indexado local | 🟦 | F1-01 |
| [F1-05](tareas/F1-05-favoritos-y-busqueda.md) | Favoritos y búsqueda sobre la base local | ⬜ | F1-01 |
| F2-01 | Interfaz Reproductor + implementación media_kit | ⬜ | F1-02, F1-03, F1-05 |
| F2-02 | Reproducción en vivo y zapping ≤ 2 s | ⬜ | F2-01 |
| F3-01 | Gestión de listas y ajustes | ⬜ | F1-03, F1-05 |
| F3-02 | Pantalla de canales en vivo (grupos, logos, virtualización) | ⬜ | F3-01 |
| F3-03 | Pantalla de reproducción y zapping (teclado en PC, PiP) | ⬜ | F2-02, F3-02 |
| F3-04 | Guía EPG en la interfaz | ⬜ | F1-04, F3-03 |
| F3-05 | Favoritos y búsqueda en la interfaz | ⬜ | F1-05, F3-02 |
| F4-01 | Rendimiento, accesibilidad y medición de umbrales | ⬜ | F3-04, F3-05 |
| F4-02 | Empaquetado y entrega v1 (APK Android y build Windows release) | ⬜ | F4-01 |
| F5-01 | Catálogo VOD por Xtream Codes (películas y series) | ⬜ | F4-02 |
| F5-02 | Pantallas y reproducción VOD | ⬜ | F5-01 |
| F6-01 | Reproductor web (`<video>` + hls.js) e interfaz adaptable | ⬜ | F4-02 |
| F6-02 | Despliegue web/PWA y pruebas en navegadores | ⬜ | F6-01 |
| F7-01 | Investigar empaquetado y soporte en LG webOS | ⬜ | F6-02 |
| F7-02 | Adaptar y probar en LG TV (control remoto, códecs) | ⬜ | F7-01 |

## Hechos externos por verificar

Nadie los da por ciertos: se miden y se anotan con fuente y fecha.

| Hecho | Dónde se verifica |
|---|---|
| Versión estable actual de Flutter y requisitos mínimos reales (Android y Windows) | Verificado 2026-12-30 (F0-01): Flutter 3.50.4 estable, Dart 3.14.4, VS Build Tools 2026 18.13.2 aceptado, Android SDK 36.1.0, JDK 21, NDK 28.2.13676358 |
| Versión de `media_kit` y compatibilidad con Flutter actual; soporte de HLS y MPEG-TS | F2-01 |
| Herramientas de build de Windows (VS Build Tools con C++) y de Android (SDK y JDK) | Verificado 2026-12-30 (F0-01): `flutter doctor -v` sin issues; APK debug y exe Windows compilados |
| Paquete SQLite disponible y compatible con Flutter actual en Android, Windows y pruebas | Verificado 2026-12-30 (F1-01): `sqflite` 2.4.8 + `sqflite_common_ffi` 2.4.8 (`sqlite3` 3.9.5); pruebas en Windows con FFI en verde. F1-02 verificó que `flutter build apk --debug` compila con estos cambios; no hay emulador API 26 local (solo API 36.1), así que la prueba de ejecución en Android 8-10 sigue pendiente |
| Formato real de la lista M3U del proveedor (variantes, grupos, atributos, URLs de streams) | Verificado 2026-12-30 (F0-02) con iptv-org: `cl.m3u` 224 canales y `spa.m3u` 2.445; HLS `.m3u8` en su mayoría, algunas URLs sin extensión, `.mpd`, `.flv`, `.php`; cabeceras `http-referrer` y `http-user-agent`; CORS `*` en las listas. Detalle en `docs/04-formatos-de-entrada.md` |
| Formato real del EPG XMLTV (tamaño, compresión, husos horarios, canales sin mapear) | Verificado 2026-12-30 (F0-02): guía de `spa.m3u` (epg.kanya.io) gzip 4,7 MB → XML 39,1 MB, 1.401 canales, 63.027 programas, fechas `+0000`; cubre 0/224 de `cl.m3u` y 43/2.445 de `spa.m3u`; sin CORS. `guides.json` de iptv-org existe; XML por sitio sin localizar |
| API real de Xtream Codes (endpoints, campos, autenticación, límites) | Sin cuenta real aún: **no verificado** con proveedor real. Decisión D17: F1-03 se implementó contra la API estándar con servidor local simulado (autenticación, `get_live_categories`, `get_live_streams` y URL de reproducción con respuestas ficticias) y se verificará cuando haya cuenta real; endpoints, campos reales y límites del proveedor siguen sin verificar |
| CORS y códecs que sirve el proveedor real (relevante para la futura web) | Muestra 2026-12-30 (F0-02, dato volátil): listas y API de iptv-org con CORS `*`; 10/10 streams de `cl.m3u` responden, CORS en 9/10 (primera medición) y 10/10 (segunda); 9/10 HLS master con H.264 y AAC (240p a 1080p); EPG de kanya sin CORS |
| Soporte de Flutter en LG webOS y empaquetado de apps webOS | F7-01 |
| Códecs y navegación con control remoto en LG webOS | F7-02 |

## Decisiones

Las decisiones (con fecha y autor) viven en `docs/01-contexto-y-decisiones.md`; aquí solo se anotan correcciones.

## Pendientes del humano

- Definir el `applicationId` definitivo (propuesta: `io.github.keivsn.iptvapp`; el humano aprobó mantener `com.example.iptv_app` como provisional) antes de la release (F4-02).
- Cuando exista una cuenta Xtream Codes real, pasarla en local para verificar F1-03 sin subirla al repositorio.
- Cuando existan listas M3U o EPG reales del usuario, probarlas en local en F1-02 y F1-04 sin subirlas al repositorio.

## Notas de los agentes

- **2026-12-30 · Arquitecto.** Entrevista cerrada (13 preguntas) y fase 0 verificada en el equipo: Windows 11, Ryzen 5 5600, 16 GB de RAM, 330 GB libres; Android Studio y SDK android-36 presentes (`adb` fuera del PATH, sin `cmdline-tools`); Flutter y Visual Studio C++ ausentes; sin repositorio git; sin datos reales aún. Decisiones D1 a D15 en `docs/01-contexto-y-decisiones.md`.
- **2026-12-30 · Arquitecto.** Núcleo generado (AGENTS.md, docs 01 a 03, plan general, estado y tareas F0-01 y F0-02). `verificar_plan.py --estricto`: OK (0 errores, 0 avisos); contexto máximo estimado 2.345 palabras. Pendiente de aprobación del humano para arrancar F0-01.
- **2026-12-30 · F0-01 (constructor).** Entorno listo: Flutter 3.50.4 + VS Build Tools 2026 18.13.2 + Android SDK 36.1.0 (cmdline-tools 24.0.0, NDK 28.2.13676358 instalados; PATH de usuario y `ANDROID_HOME` actualizados). `flutter doctor -v`: No issues found. Proyecto Flutter `iptv_app` creado en la raíz (android y windows), `minSdk = 26`. TDD: rojo `flutter test` (0 widgets con `iptv-app`) → verde (+2 pruebas) y `flutter analyze` sin issues. `flutter build apk --debug` OK; `flutter build windows --debug` OK; exe de Windows arrancó (257.9 MB en debug) y app instalada y corriendo en emulador Medium_Phone_API_36.1 con el texto `iptv-app` en pantalla. Rama `f0-01-entorno-y-proyecto-base`. En revisión.
- **2026-12-30 · F0-01 (revisor independiente).** Veredicto: **APROBAR**. `flutter analyze` y `flutter test` (+2) en verde, `flutter doctor -v` sin issues. Hallazgos menores: orden TDD en un solo commit, README/comentarios de plantilla en inglés y etiqueta visible `iptv_app`; los tres se corrigieron después (commit 2a6a5cd: etiqueta `iptv-app` en Android y ventana Windows, README en español). Pendiente: visto bueno del humano para pasar F0-01 a ✅.
- **2026-12-30 · F0-02 (constructor).** Datos reales analizados: `cl.m3u` (224 canales, 45 KB, 24 grupos, 90 hosts) y `spa.m3u` (2.445 canales, 528 KB, 77 grupos, 864 hosts), ambas de iptv-org con CORS `*`; HLS H.264 + AAC en la muestra (10/10 responden, CORS 9/10 y luego 10/10). EPG de `spa.m3u` (kanya): gzip 4,7 MB → XML 39,1 MB, 1.401 canales, 63.027 programas, cubre 0/224 de `cl.m3u` y 43/2.445 de `spa.m3u`, sin CORS. Xtream Codes: sin cuenta real, no verificado. Escrito `docs/04-formatos-de-entrada.md`. Rama `f0-02-datos-reales-y-formatos`. En revisión.
- **2026-12-30 · F0-02 (revisor independiente).** Veredicto inicial: **DEVOLVER**. Hallazgos: cifra errónea de `guides.json` (decía 150; son 56 entradas / 35 canales con `channel` terminado en `.cl`), faltaba el `PLAN-DE-TAREA.md` de F0-02, la fila de extensiones de `spa.m3u` no sumaba 2.445 (faltaban 3 URLs `*.workers.dev`), la muestra CORS/códecs debía rotularse como volátil y con fechas, y faltaban ejemplos de líneas M3U y EPG. Todo corregido en el commit a7d3d98; re-revisión: **APROBAR** (un hallazgo menor de formato, corregido después). Pendiente: visto bueno del humano para pasar F0-02 a ✅.
- **2026-12-30 · Cierre de fase 0 (informe).**
  - Fase 0 cerrada el 2026-12-30 por Kevin.
  - Hecho: F0-01 entorno y proyecto base (`flutter doctor` sin issues; APK debug y exe Windows compilados y ejecutados; revisor APROBAR) y F0-02 formatos reales (`docs/04-formatos-de-entrada.md`; revisor APROBAR).
  - Diferencias con el plan: EPG de kanya cubre 0/224 de `cl.m3u` y 43/2.445 de `spa.m3u` → decisión D16: opción A (XMLTV genérico con "Sin programación"); Xtream sin cuenta real → decisión D17: opción A (API estándar con servidor simulado y ajuste con cuenta real); listas reales no disponibles → decisión D18: `cl.m3u` y `spa.m3u` de iptv-org más pruebas sintéticas para los huecos.
  - Hechos verificados: tabla de hechos externos (2026-12-30, F0-01 y F0-02).
  - Cambios a la hoja de ruta: F1-02 y F1-03 pasan a depender también de F1-01 (usan el repositorio SQLite); propuesto al abrir la fase 1, pendiente de confirmación del humano.
  - Aprendido: el EPG real puede venir vacío o sin coincidencias; Xtream y las credenciales en URL solo se validan con servidor simulado hasta tener cuenta real.
  - Puerta PF0 cerrada el 2026-12-30 por Kevin: resultado aprobado (F0-01, F0-02, EPG A, Xtream A, listas iptv-org), informe `docs/04-formatos-de-entrada.md` y este cierre. Decisiones D16 a D18 en `docs/01-contexto-y-decisiones.md`.
- **2026-12-30 · Limpieza del repositorio (constructor).** A pedido del humano, `Core Directives/` salió de Git y se purgó del historial (queda solo en local, en `.gitignore`), y se eliminaron las ramas ya fusionadas. Revisión de archivos versionados e historial: sin credenciales, IPs ni listas privadas; los ejemplos usan dominios `.invalid`. Se reescribió el historial y se force-push a `main` (el repositorio de GitHub es público).
- **2026-12-30 · F1-01 (constructor).** Opción A aprobada por el humano: `sqflite` 2.4.8 + `sqflite_common_ffi` 2.4.8, anotada en `docs/03-arquitectura.md`. Modelos puros en `lib/dominio/` (`Fuente`, `Grupo`, `Canal`, `CanalEpg`, `Programa`, `Favorito`, `Ajuste`), normalización de texto y contratos de repositorio; implementación SQLite en `lib/datos/` con claves foráneas activas, unicidad, índices y columna `nombre_normalizado`, upsert EPG sin borrar programas y lotes en transacción. TDD: rojo por ausencia de clases y métodos → verde con 17 pruebas nuevas (19 en total) y `flutter analyze` sin issues. Medición en Windows: 10.000 canales en 337–557 ms y 10.000 programas EPG en 128–247 ms (inserción por lotes en memoria). Rama `f1-01-modelo-de-datos-y-sqlite`. En revisión.
- **2026-12-30 · F1-01 (revisión independiente, primera vuelta).** Veredicto inicial: **DEVOLVER**. Bloqueante: los UPSERT `ON CONFLICT ... DO UPDATE` exigían SQLite 3.24+, no disponible en Android 8-10 (API 26-29), donde `sqflite` usa el SQLite del dispositivo. Menores: el índice no acelera la búsqueda con `instr`, faltaba prueba de atomicidad de lote y `listarCanales` no pagina. Corregido en `52a1047`: `guardarCanalesEpg` y `guardarProgramas` usan `INSERT OR IGNORE` + `UPDATE` (compatible con SQLite 3.18, sin borrar filas ni disparar la cascada), se agregó la prueba de rollback de lote (20 pruebas en verde) y se documentó que listas grandes usan `buscarCanales`; la medición de búsqueda y la paginación de interfaz quedan para F1-05/F3. Reenviada a revisión.
- **2026-12-30 · F1-01 (revisor independiente, re-revisión).** Veredicto final: **APROBAR**. `flutter analyze` sin issues y `flutter test` con 20 pruebas en verde; medición de la prueba masiva: 10.000 canales en 449 ms y 10.000 programas EPG en 353 ms. Sin hallazgos bloqueantes ni importantes; quedan dos menores para después: el índice de nombre no acelera `instr` (medir y ajustar búsqueda en F1-05) y `listarCanales` no pagina (el contrato remite a `buscarCanales`). La prueba en emulador Android API 26 queda para F1-02. Pendiente: visto bueno del humano para pasar F1-01 a ✅.
- **2027-01-01 · F1-01 aprobada por el humano.** Kevin dio el visto bueno el 2027-01-01: F1-01 pasa a ✅ y la rama `f1-01-modelo-de-datos-y-sqlite` se fusiona a `main`. El `applicationId` sigue provisional (`com.example.iptv_app`) hasta F4-02. Sobre la caché del commit viejo en GitHub, el humano indicó que basta con haber quitado `Core Directives/`; no se hacen más cambios de visibilidad.
- **2027-01-01 · F1-02 (constructor).** Plan aprobado por el humano (duplicados se conservan; en cabeceras repetidas gana `#EXTVLCOPT`). El humano confirmó mantener el mapa de dependencias actual (F1-02 y F1-03 dependen también de F1-01). Rama `f1-02-lector-m3u` abierta desde `main` (`d809983`).
- **2027-01-01 · F1-02 (constructor, implementación).** Lector tolerante en `lib/datos/lector_m3u.dart` (cabecera y `x-tvg-url`, BOM/CRLF, atributos con comas, `#EXTGRP`, `#EXTVLCOPT` no vacío con prioridad sobre atributo, `#KODIPROP` y líneas desconocidas ignoradas, URL conservada tal cual, ordinal de `#EXTINF` en `idOrigen`, duplicados conservados). Descargador en `lib/datos/descargador_m3u.dart` con `dart:io`, tiempo de espera, UTF-8 con reemplazo y `ErrorM3u` sin URL ni credenciales. Importador en `lib/datos/importador_m3u.dart` con `Isolate.run`, devolución de `x-tvg-url` y guardado por lotes con `RepositorioCanales`. TDD por componente: 9 pruebas rojas de parseo, 6 de descarga/archivo y 7 de importación/isolate (22 nuevas; 42 en total), en verde con `flutter analyze` sin issues. Listas públicas locales en `%TEMP%` (no versionadas): `cl.m3u` 224 canales, 20 grupos normalizados, 49 ms; `spa.m3u` 2.445 canales, 28 grupos normalizados, `x-tvg-url` devuelto, 137 ms (los grupos crudos 24/77 se reducen por la regla del primer segmento antes de `;`). Carga sintética de 10.000 canales: parseo aislado 52–69 ms con 47–63 latidos del hilo principal; importación completa 276–436 ms con 192–276 latidos; conteos 10.000 canales y 20 grupos. `flutter build apk --debug` OK. En revisión.
- **2027-01-01 · F1-02 (revisión independiente, primera vuelta).** Veredicto inicial: **DEVOLVER**. Bloqueante: `HttpClient.getUrl` lanza `ArgumentError` (que no hereda de `Exception`) con la URI completa cuando el esquema no es HTTP/HTTPS o falta el host, y el descargador no lo capturaba; una URL con credenciales podía quedar expuesta inyectada en el mensaje de error. Corregido en `cff2fb6`: validación previa de esquema HTTP/HTTPS y host no vacío, captura defensiva de `ArgumentError` como `ErrorM3u` genérico y dos pruebas nuevas (44 en total, `flutter analyze` sin issues y `flutter test` en verde). Menores para después: importación no atómica y no reimportable (resolver en F3-01 al gestionar listas), pico de memoria por materializar la lista y guardar en un solo lote (trocear en tarea posterior) y prueba de no bloqueo con umbral más estricto. Reenviada a revisión.
- **2027-01-01 · F1-02 (revisor independiente, re-revisión).** Veredicto final: **APROBAR**. El bloqueante quedó corregido y verificado; sin bloqueantes ni importantes nuevos. `flutter analyze` sin issues, `flutter test` con 44 pruebas en verde, `verificar_plan.py --estricto` OK (0 errores, 0 avisos) y árbol limpio. Se mantienen los tres menores anotados para tareas posteriores. Pendiente: visto bueno del humano para pasar F1-02 a ✅ y fusionar la rama `f1-02-lector-m3u`.
- **2027-01-01 · F1-02 aprobada por el humano.** Kevin dio el visto bueno el 2027-01-01: F1-02 pasa a ✅ y la rama `f1-02-lector-m3u` se fusiona a `main`. Los tres menores (importación no atómica/no reimportable en F3-01, pico de memoria por lote único y umbral más estricto de no bloqueo) quedan anotados para tareas posteriores. Siguen pendientes la prueba de ejecución en Android API 26 (solo hay emulador API 36.1) y las listas reales del usuario cuando existan.
- **2027-01-02 · F1-03 (constructor).** Plan aprobado por el humano con énfasis en la seguridad del usuario: se guardan todas las categorías válidas como grupos (deduplicadas por nombre), los canales sin categoría o con categoría desconocida van a `"Sin grupo"`, la URL de reproducción es `/live/usuario/clave/id` sin extensión por defecto (extensión configurable) y se acepta `auth` verdadero (`1`, `true`, `"1"`). Refuerzo de seguridad: solo HTTP/HTTPS sin credenciales embebidas ni ruta/consulta/fragmento, sin redirecciones automáticas, URLs armadas con `Uri` y segmentos codificados, errores estáticos `ErrorXtream` sin URL/credenciales/cuerpo de respuesta ni logs. Rama `f1-03-cliente-xtream-codes` abierta desde `main` (`b079436`). En curso.
- **2027-01-02 · F1-03 (constructor, implementación).** Cliente Xtream en `lib/datos/cliente_xtream.dart`: `ConfigXtream` (servidor/puerto/usuario/clave/extension/tiempo de espera; rechaza `userInfo`, ruta, consulta, fragmento y puertos inválidos), URLs `player_api.php` y `/live/usuario/clave/id` con extensión configurable y segmentos codificados, `autenticar`, `obtenerCategoriasEnVivo` y `obtenerCanalesEnVivo` con parseo tolerante y `ErrorXtream` estático; `HttpClient` sin redirecciones automáticas, timeout y cierre forzado. Importador en `lib/datos/importador_xtream.dart`: lee la `Fuente` xtream de SQLite, autentica, descarga categorías y canales, guarda todas las categorías como grupos (deduplicadas por nombre), asigna `"Sin grupo"` a canales sin categoría/desconocida solo si hace falta, guarda canales por lotes con URL de reproducción, `tvgId`, `logo`, `idOrigen` y devuelve conteos sin credenciales. TDD por componente: 21 pruebas rojas del cliente y 7 del importador (28 nuevas; 72 en total), `flutter analyze` sin issues, `flutter test` en verde y `verificar_plan.py --estricto` OK. Pruebas solo con `usuario-ficticio`/`clave-ficticia`, dominios `.invalid` y servidor `HttpServer` local en loopback; verificado que timeout, HTTP 401/500, JSON inválido, redirección 302 y configuración inválida no exponen usuario, clave, dominio, URL ni cuerpo. Endpoints reales de Xtream siguen **no verificados** con cuenta real (D17); reimportación/atomicidad conjunta queda para F3-01. Rama `f1-03-cliente-xtream-codes`. En revisión.
- **2027-01-02 · F1-03 (revisor independiente).** Veredicto final: **APROBAR**. Revisó el diff/commits desde `main` (`b079436`), orden TDD, alcance, criterios y seguridad del usuario: sin bloqueantes ni hallazgos importantes. Evidencia: `flutter analyze` sin issues, `flutter test` con 72 pruebas en verde (28 nuevas), `dart format --output=none --set-exit-if-changed` sin cambios, `verificar_plan.py --estricto` OK (0 errores, 0 avisos), `git diff --check` limpio y rama sincronizada con `origin/f1-03-cliente-xtream-codes`. Hallazgos menores anotados para tareas posteriores: materialización de la respuesta JSON y la lista completa de canales y guardado en un solo lote (trocear/valorar isolate, coherente con F1-02), ampliar casos límite (fragmento `#`, credenciales/id con `?`, `#`, `&`, no ASCII y mensaje específico de timeout) y marcar pasos locales del plan (hecho). Endpoints reales siguen **no verificados** (D17). Pendiente: visto bueno del humano para pasar F1-03 a ✅ y fusionar la rama `f1-03-cliente-xtream-codes`.
- **2027-01-02 · F1-03 aprobada por el humano.** Kevin dio el visto bueno el 2027-01-02: F1-03 pasa a ✅ y la rama `f1-03-cliente-xtream-codes` se fusiona a `main`. Los tres menores (troceo/valoración de isolate para respuestas grandes, casos límite adicionales y mensaje específico de timeout) quedan anotados para tareas posteriores. Los endpoints reales de Xtream siguen **no verificados** hasta contar con una cuenta real (D17); la prueba de ejecución en Android API 26 sigue pendiente.
- **2027-01-02 · F1-04 (constructor).** Plan A aprobado por el humano: dependencia `xml: ^7.4.0` (streaming SAX; anotada en `docs/03-arquitectura.md`), opción A de una guía activa con reemplazo global ampliando `RepositorioEpg` sin migrar esquema y fechas sin offset interpretadas como hora local del dispositivo y convertidas a UTC. Tolerancia: elementos/atributos desconocidos ignorados, primer `display-name`/`title`/`desc` no vacío, canal sin nombre usa su id, programa sin título queda con título vacío, canales sin programas se guardan y programa de canal no declarado crea canal mínimo; XML mal formado al final conserva los lotes ya completos. Streaming en isolate trabajador con lotes de 500 y acuse al hilo principal; `ErrorEpg` estático sin URL/ruta/credenciales/cuerpo ni excepción XML; sin redirecciones automáticas, tiempo de espera y cierre forzado. Rama `f1-04-lector-epg-xmltv` abierta desde `main` (`12c7a76`). En curso.
