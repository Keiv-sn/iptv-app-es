# F1-04 · Lector de EPG XMLTV e indexado local
<!-- tarea: id=F1-04 fase=1 depende=F1-01 genera=- -->

> Antes de empezar: `AGENTS.md` y la sección EPG de `docs/04-formatos-de-entrada.md`; revisa `docs/03-arquitectura.md` para el parseo en segundo plano.
> **Depende de:** F1-01 · **Rama:** `f1-04-lector-epg-xmltv`

## Objetivo

Leer guías XMLTV desde URL o archivo (con o sin gzip), en streaming y en segundo plano, y guardar canales y programas en SQLite indexados por `tvg-id` y por tiempo, con consultas de "ahora" y "siguiente".

## Alcance

- Lector en `lib/datos/`: detectar gzip por cabecera o extensión y descomprimir en streaming (sin cargar los 39 MB en memoria); aceptar XMLTV plano.
- Parsear `<channel id>` y `<programme start stop channel>` con títulos y descripciones si están; convertir fechas `AAAAMMDDhhmmss +ZZZZ` (y variantes sin offset o con offset con dos puntos) a UTC/instante local; tolerar elementos desconocidos, programas sin título, canales sin programas y XML mal formado al final sin perder lo ya leído.
- Elegir un parser XML en streaming; si requiere un paquete nuevo, pedir aprobación del humano en `PLAN-DE-TAREA.md` antes de agregarlo (regla 7 de `AGENTS.md`).
- Guardar por lotes con el repositorio de F1-01, reemplazando la guía anterior de la misma fuente; mapear por `tvg-id` exacto y consultar programación actual y siguiente por canal; canal sin coincidencia devuelve vacío ("Sin programación").
- Pruebas con guías sintéticas: XML plano y gzip, offsets positivos y negativos, fechas sin offset, canal mapeado y no mapeado, programas vacíos y una guía grande sintética (por ejemplo 50.000 programas) para comprobar que el guardado es por lotes y no crece la memoria sin control.

## Fuera de alcance

- Mostrar la guía en la interfaz (F3-04), integrar `x-tvg-url` de M3U (se conecta cuando F1-02 exista), resolver EPG de Xtream.

## Pruebas primero (rojo)

- Pruebas de parseo de fechas y husos, lectura de XML/gzip, mapeo por `tvg-id`, consulta ahora/siguiente y tolerancia a errores; fallan sin el lector.
- Prueba de guía sintética grande que verifica conteos y que el parseo/guardado se hace por lotes.

## Criterios de aceptación

- La guía de kanya descargada en local (fuera del repositorio) se puede leer sin cargar el XML completo en memoria y deja los conteos esperados (1.401 canales, 63.027 programas) en una prueba manual anotada.
- Consultas de ahora y siguiente funcionan con programas en UTC y con canal sin guía.
- Dependencias nuevas, si las hay, aprobadas por el humano y anotadas.
- `flutter analyze` y `flutter test` en verde.

## Evidencia

Salida roja y verde, medición con la guía de kanya (tiempo y memoria aproximados), pruebas de husos y ahora/siguiente, y comandos de verificación.
