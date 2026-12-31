# F1-02 · Lector de listas M3U (URL y archivo)
<!-- tarea: id=F1-02 fase=1 depende=F0-02,F1-01 genera=- -->

> Antes de empezar: `AGENTS.md` y las reglas de M3U de `docs/04-formatos-de-entrada.md`; apóyate en `docs/03-arquitectura.md`.
> **Depende de:** F0-02, F1-01 · **Rama:** `f1-02-lector-m3u`

## Objetivo

Leer listas M3U desde URL o archivo local, en segundo plano, y guardarlas normalizadas en SQLite con el repositorio de F1-01, cumpliendo las reglas de `docs/04-formatos-de-entrada.md` y tolerando variantes de fuentes reales.

## Alcance

- Lector tolerante en `lib/datos/`: `#EXTM3U` con o sin atributos (incluido `x-tvg-url`), BOM y CRLF, UTF-8 con reemplazo en bytes inválidos, líneas desconocidas ignoradas.
- Por cada `#EXTINF`: nombre tras la coma, `tvg-id`, `tvg-logo`, `group-title` (si trae `;`, primer segmento no vacío; si falta, usar `#EXTGRP:<grupo>` como respaldo) y `http-referrer`/`http-user-agent` como atributo o en `#EXTVLCOPT:clave=valor`.
- Asociar la primera línea que no empiece por `#`; descartar entradas sin URL; no exigir extensión `.m3u8`; conservar la URL tal cual, aunque traiga usuario y contraseña (nunca escribirla en registros ni en errores).
- Descarga por HTTP con `dart:io` (sin dependencias nuevas), tiempo de espera y error claro; lectura de archivo local y de texto en memoria para pruebas.
- Parseo en isolate (`Isolate.run` o equivalente) y guardado por lotes en SQLite. Devolver `x-tvg-url` al llamador para la futura tarea de EPG.
- Pruebas con listas sintéticas que cubran los huecos de las listas públicas: credenciales ficticias en la URL, `#EXTGRP`, `#KODIPROP` ignorado, atributos con comas, CRLF/BOM, URL sin extensión, `.mpd`/`.flv`, entrada sin URL, duplicados y una lista de 10.000 canales; prueba de servidor HTTP local para la URL (sin red real).

## Fuera de alcance

- Descargar EPG (F1-04), interfaz de gestión de listas (fase 3), Xtream (F1-03).
- Guardar listas o URLs reales en el repositorio.

## Pruebas primero (rojo)

- Pruebas de parseo por casos (cabeceras, grupos, cabeceras por stream, URLs raras, tolerancia a basura) y de integración con SQLite en memoria; deben fallar contra un lector vacío.
- Prueba de servidor local para URL y prueba de carga de 10.000 canales que verifique conteos y que no bloquea el hilo principal.

## Criterios de aceptación

- `cl.m3u` y `spa.m3u` (descargadas en local, fuera del repositorio) se leen y guardan con los conteos documentados (224 y 2.445 canales).
- Todas las variantes del alcance y los huecos sintéticos tienen prueba en verde.
- Ningún registro imprime URLs completas con credenciales.
- `flutter analyze` y `flutter test` en verde.

## Evidencia

Salida roja y verde, conteos obtenidos con las dos listas públicas, extracto de las pruebas sintéticas y comandos de verificación.
