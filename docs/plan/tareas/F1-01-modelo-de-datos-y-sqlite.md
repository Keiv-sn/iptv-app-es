# F1-01 · Modelo de datos y almacenamiento local SQLite
<!-- tarea: id=F1-01 fase=1 depende=F0-02 genera=- -->

> Antes de empezar: `AGENTS.md`, `docs/03-arquitectura.md` y `docs/02-alcance-y-calidad.md`. No toques otras tareas.
> **Depende de:** F0-02 · **Rama:** `f1-01-modelo-de-datos-y-sqlite`

## Objetivo

Dejar definidos los modelos de dominio y la capa de persistencia SQLite (esquema, migraciones y repositorios) para fuentes, grupos, canales, programas, favoritos y ajustes, con pruebas en verde.

## Alcance

- Modelos puros en `lib/dominio/` (sin Flutter, sin SQLite): fuente/lista, grupo, canal, programa, favorito y ajustes, con identificadores estables y los campos de `docs/04-formatos-de-entrada.md` (tvg-id, logo, grupo, URL, cabeceras `http-referrer` y `http-user-agent` por canal, id de origen).
- Contratos de repositorio en `dominio` e implementación SQLite en `lib/datos/`. El paquete SQLite se elige en `PLAN-DE-TAREA.md` y el humano aprueba la dependencia antes de agregarla (regla 7 de `AGENTS.md`). Opciones a evaluar: `sqflite` + `sqflite_common_ffi` (Windows y pruebas) o `drift`.
- Esquema con tablas para fuentes, grupos, canales, programas, favoritos y ajustes; claves foráneas activas, restricciones únicas, índices para búsqueda y para consultas por `tvg-id` y por rango de tiempo; columna normalizada (sin tildes y en minúsculas) para búsqueda de canales.
- Migraciones versionadas y apertura de base en memoria para pruebas.
- Operaciones masivas por lotes dentro de transacciones (guardar lista parseada y programas EPG sin fila por fila) sin cargar listas ni EPG completos en memoria.

## Fuera de alcance

- Leer M3U, Xtream o EPG (tareas F1-02, F1-03 y F1-04).
- Pantallas, reproductor o `media_kit`.
- Elegir la fuente EPG o los endpoints Xtream (ya decidido en PF0).

## Pruebas primero (rojo)

- Pruebas de modelos y repositorios contra SQLite en memoria que fallen al inicio: guardar y recuperar fuentes, grupos, canales, programas, favoritos y ajustes; borrar una fuente elimina sus grupos, canales y favoritos (cascada); unicidad e integridad; normalización de búsqueda; inserción masiva en lote; persistencia de cabeceras por canal.
- Prueba de reapertura/migración: cerrar y abrir la base conserva datos y versión de esquema.

## Criterios de aceptación

- `dominio` no importa Flutter ni SQLite; `datos` implementa los contratos.
- Esquema y repositorios cubiertos por pruebas en verde, incluida la cascada y las operaciones por lote.
- El paquete SQLite elegido quedó aprobado por el humano y registrado en `docs/03-arquitectura.md` (línea "SQLite").
- `flutter analyze` y `flutter test` en verde.

## Evidencia

Salida roja inicial, salida verde final, dependencia aprobada, decisión del paquete y resultado de `flutter analyze` y `flutter test`. Anotar la medición de inserción masiva si se hizo.
